import 'dart:async';
import 'dart:isolate';

import 'javascript_runtime.dart';
import 'models.dart';
import 'plugin_host.dart';
import 'plugin_html.dart';
import 'plugin_http.dart';
import 'quickjs_runtime.dart';

typedef RuntimeFactory = JavaScriptRuntime Function(RuntimeLimits limits);

/// Creates the HTTP policy/client for ONE run (it owns the run's request
/// budget and is closed when the run ends). To give plugins no network at all,
/// pass no factory.
typedef HttpApiFactory = HttpApi Function();

class PluginRunRequest {
  const PluginRunRequest({
    required this.pluginId,
    required this.source,
    this.function = 'getCatalog',
    this.args,
    this.limits = const RuntimeLimits(),
  });

  final String pluginId;
  final String source;

  /// The exported function to call (see `PluginCapability.function`).
  final String function;

  /// The single argument passed to [function]: a JSON-encodable value.
  final Object? args;
  final RuntimeLimits limits;

  Map<String, Object?> toMap() => {
        'pluginId': pluginId,
        'source': source,
        'function': function,
        'args': args,
        'timeoutMs': limits.timeoutMs,
        'asyncTimeoutMs': limits.asyncTimeoutMs,
        'memoryLimitBytes': limits.memoryLimitBytes,
        'stackSizeBytes': limits.stackSizeBytes,
      };

  static PluginRunRequest fromMap(Map<String, Object?> m) => PluginRunRequest(
        pluginId: m['pluginId'] as String,
        source: m['source'] as String,
        function: m['function'] as String,
        args: m['args'],
        limits: RuntimeLimits(
          timeoutMs: m['timeoutMs'] as int,
          asyncTimeoutMs: m['asyncTimeoutMs'] as int,
          memoryLimitBytes: m['memoryLimitBytes'] as int,
          stackSizeBytes: m['stackSizeBytes'] as int,
        ),
      );
}

class PluginRunOutcome {
  const PluginRunOutcome(this.json, this.logs);

  /// Raw decoded JSON returned by the plugin (not yet validated).
  final Object? json;
  final List<String> logs;
}

abstract class PluginExecutor {
  /// Runs one function of one plugin in a fresh engine.
  Future<PluginRunOutcome> run(PluginRunRequest request);
}

/// The shared run sequence: create engine, install host, load, check, call
/// (awaiting async plugins), always dispose. Throws [PluginException] only.
///
/// [http] is the network. Without it the plugin has no `http` global.
Future<PluginRunOutcome> runPluginWith(
  RuntimeFactory factory,
  PluginRunRequest request, {
  HttpTransport? http,
}) async {
  final logs = <String>[];
  final JavaScriptRuntime runtime;
  try {
    runtime = factory(request.limits);
  } on PluginException {
    rethrow;
  } catch (e) {
    throw PluginException(
      PluginErrorCode.runtimeCrashed,
      'Could not start the JavaScript engine: $e',
    );
  }
  try {
    runtime.installHost(PluginHost(onLog: logs.add, http: http, html: HtmlApi()));
    runtime.loadModule(request.source, sourceName: '${request.pluginId}/entry');
    if (!runtime.hasFunction(request.function)) {
      throw PluginException(
        PluginErrorCode.functionMissing,
        'Plugin does not export a ${request.function} function '
        '(assign it to module.exports).',
      );
    }
    final json = await runtime.callFunctionJson(
      request.function,
      args: request.args,
    );
    return PluginRunOutcome(json, logs);
  } finally {
    runtime.dispose();
  }
}

/// Runs on the calling isolate. Used by tests; blocks the caller while the
/// script runs (bounded by the engine timeout), and awaits `http` on the same
/// event loop.
class InProcessExecutor implements PluginExecutor {
  InProcessExecutor(this.factory, {this.httpApiFactory});
  final RuntimeFactory factory;
  final HttpApiFactory? httpApiFactory;

  @override
  Future<PluginRunOutcome> run(PluginRunRequest request) async {
    final api = httpApiFactory?.call();
    try {
      return await runPluginWith(factory, request, http: api?.handle);
    } finally {
      api?.close();
    }
  }
}

/// Runs each execution in a short-lived background isolate with a fresh
/// QuickJS engine. Two layers of time limit:
///  1. the engine's own interrupt (`RuntimeLimits.timeoutMs`) plus the
///     awaited-run budget (`RuntimeLimits.asyncTimeoutMs`),
///  2. a hard wall-clock limit after which the isolate is killed.
///
/// `http` calls made by the plugin are relayed to THIS (the main) isolate and
/// served by an [HttpApi] from [httpApiFactory], because the app's Dio cannot
/// be sent to another isolate. That also keeps the network policy outside the
/// sandbox. Without a factory, plugins get no `http` global.
class IsolateExecutor implements PluginExecutor {
  IsolateExecutor({
    this.httpApiFactory,
    this.hardTimeoutSlack = const Duration(seconds: 3),
  });

  final HttpApiFactory? httpApiFactory;
  final Duration hardTimeoutSlack;

  @override
  Future<PluginRunOutcome> run(PluginRunRequest request) async {
    final port = ReceivePort();
    final api = httpApiFactory?.call();
    final result = Completer<Object?>();
    final subscription = port.listen((message) {
      if (message is Map && message['type'] == 'http') {
        unawaited(_serveHttp(api, message));
      } else if (!result.isCompleted) {
        result.complete(message);
      }
    });
    Isolate? isolate;
    try {
      isolate = await Isolate.spawn<List<Object?>>(
        _isolateEntry,
        [port.sendPort, request.toMap(), api != null],
        onError: port.sendPort,
        onExit: port.sendPort,
        errorsAreFatal: true,
      );
      final message = await result.future.timeout(
        Duration(milliseconds: request.limits.asyncTimeoutMs) + hardTimeoutSlack,
      );
      return _decode(message);
    } on TimeoutException {
      throw const PluginException(
        PluginErrorCode.timeout,
        'Plugin did not finish in time and was terminated.',
      );
    } on PluginException {
      rethrow;
    } catch (e) {
      throw PluginException(
        PluginErrorCode.runtimeCrashed,
        'Could not run the plugin: $e',
      );
    } finally {
      isolate?.kill(priority: Isolate.immediate);
      api?.close();
      await subscription.cancel();
      port.close();
    }
  }

  Future<void> _serveHttp(HttpApi? api, Map<dynamic, dynamic> message) async {
    final reply = message['reply'] as SendPort;
    final String response = api == null
        ? HttpApi.errorJson('unavailable', 'Network access is not available.')
        : await api.handle(message['request'] as String);
    reply.send(response);
  }

  PluginRunOutcome _decode(Object? message) {
    if (message is Map) {
      if (message['ok'] == true) {
        return PluginRunOutcome(
          message['json'],
          (message['logs'] as List).cast<String>(),
        );
      }
      final codeName = message['code'] as String?;
      final code = PluginErrorCode.values.firstWhere(
        (c) => c.name == codeName,
        orElse: () => PluginErrorCode.runtimeCrashed,
      );
      throw PluginException(code, (message['message'] as String?) ?? 'Failed.');
    }
    // A List is an uncaught error from the isolate; null means it exited
    // without sending a result.
    throw PluginException(
      PluginErrorCode.runtimeCrashed,
      message is List
          ? 'Plugin runtime crashed: ${message.first}'
          : 'Plugin runtime exited unexpectedly.',
    );
  }
}

/// Plugin-isolate side of the `http` relay: send the request to the main
/// isolate and wait for its single reply.
Future<String> _relayHttp(SendPort main, String requestJson) async {
  final reply = ReceivePort();
  try {
    main.send({
      'type': 'http',
      'request': requestJson,
      'reply': reply.sendPort,
    });
    return await reply.first as String;
  } finally {
    reply.close();
  }
}

Future<void> _isolateEntry(List<Object?> args) async {
  final port = args[0] as SendPort;
  final request = PluginRunRequest.fromMap(
    (args[1] as Map).cast<String, Object?>(),
  );
  final hasHttp = args[2] as bool;
  Map<String, Object?> result;
  try {
    final outcome = await runPluginWith(
      QuickJsPluginRuntime.new,
      request,
      http: hasHttp ? (json) => _relayHttp(port, json) : null,
    );
    result = {'ok': true, 'json': outcome.json, 'logs': outcome.logs};
  } on PluginException catch (e) {
    result = {'ok': false, 'code': e.code.name, 'message': e.message};
  } catch (e) {
    result = {
      'ok': false,
      'code': PluginErrorCode.runtimeCrashed.name,
      'message': e.toString().split('\n').first,
    };
  }
  port.send(result);
}
