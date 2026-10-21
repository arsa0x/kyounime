import 'dart:async';
import 'dart:isolate';

import 'javascript_runtime.dart';
import 'models.dart';
import 'plugin_host.dart';
import 'quickjs_runtime.dart';

typedef RuntimeFactory = JavaScriptRuntime Function(RuntimeLimits limits);

class PluginRunRequest {
  const PluginRunRequest({
    required this.pluginId,
    required this.source,
    this.limits = const RuntimeLimits(),
  });

  final String pluginId;
  final String source;
  final RuntimeLimits limits;

  Map<String, Object?> toMap() => {
        'pluginId': pluginId,
        'source': source,
        'timeoutMs': limits.timeoutMs,
        'memoryLimitBytes': limits.memoryLimitBytes,
        'stackSizeBytes': limits.stackSizeBytes,
      };

  static PluginRunRequest fromMap(Map<String, Object?> m) => PluginRunRequest(
        pluginId: m['pluginId'] as String,
        source: m['source'] as String,
        limits: RuntimeLimits(
          timeoutMs: m['timeoutMs'] as int,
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
  Future<PluginRunOutcome> runGetCatalog(PluginRunRequest request);
}

/// The shared run sequence: create engine, install host, load, check, call,
/// always dispose. Throws [PluginException] only.
PluginRunOutcome runGetCatalogWith(
  RuntimeFactory factory,
  PluginRunRequest request,
) {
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
    runtime.installHost(PluginHost(onLog: logs.add));
    runtime.loadModule(request.source, sourceName: '${request.pluginId}/entry');
    if (!runtime.hasFunction('getCatalog')) {
      throw const PluginException(
        PluginErrorCode.functionMissing,
        'Plugin does not export a getCatalog function '
        '(assign it to module.exports).',
      );
    }
    final json = runtime.callFunctionJson('getCatalog');
    return PluginRunOutcome(json, logs);
  } finally {
    runtime.dispose();
  }
}

/// Runs on the calling isolate. Used by tests; blocks the caller while the
/// script runs (bounded by the engine timeout).
class InProcessExecutor implements PluginExecutor {
  InProcessExecutor(this.factory);
  final RuntimeFactory factory;

  @override
  Future<PluginRunOutcome> runGetCatalog(PluginRunRequest request) async =>
      runGetCatalogWith(factory, request);
}

/// Runs each execution in a short-lived background isolate with a fresh
/// QuickJS engine. Two layers of time limit:
///  1. the engine's own interrupt (`RuntimeLimits.timeoutMs`),
///  2. a hard wall-clock limit after which the isolate is killed.
class IsolateExecutor implements PluginExecutor {
  IsolateExecutor({this.hardTimeoutSlack = const Duration(seconds: 3)});

  final Duration hardTimeoutSlack;

  @override
  Future<PluginRunOutcome> runGetCatalog(PluginRunRequest request) async {
    final port = ReceivePort();
    Isolate? isolate;
    try {
      isolate = await Isolate.spawn<List<Object?>>(
        _isolateEntry,
        [port.sendPort, request.toMap()],
        onError: port.sendPort,
        onExit: port.sendPort,
        errorsAreFatal: true,
      );
      final message = await port.first.timeout(
        Duration(milliseconds: request.limits.timeoutMs) + hardTimeoutSlack,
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
      port.close();
    }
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

void _isolateEntry(List<Object?> args) {
  final port = args[0] as SendPort;
  final request = PluginRunRequest.fromMap(
    (args[1] as Map).cast<String, Object?>(),
  );
  Map<String, Object?> result;
  try {
    final outcome = runGetCatalogWith(QuickJsPluginRuntime.new, request);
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
