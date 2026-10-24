// End-to-end tests of the plugin `http` and `HTML` globals through the REAL
// QuickJS engine (async/await, Promises, the bridge, the isolate relay).
//
// These need the native QuickJS library. If it cannot be loaded in the test
// host, the whole file is skipped with a message instead of failing; run it on
// a desktop device then (`flutter test -d linux|macos|windows`, or as an
// integration_test).
import 'dart:async';
import 'dart:io' show InternetAddress;
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/plugins/javascript_runtime.dart';
import 'package:kyounime/plugins/models.dart';
import 'package:kyounime/plugins/plugin_executor.dart';
import 'package:kyounime/plugins/plugin_http.dart';
import 'package:kyounime/plugins/quickjs_runtime.dart';

class _Site implements HttpClientAdapter {
  _Site(this.respond);
  final FutureOr<ResponseBody> Function(RequestOptions options) respond;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

const _listing = '''
<ul>
  <li class="item" data-id="a1"><a href="https://cdn.example/a1">  Frieren </a></li>
  <li class="item" data-id="a2"><a href="https://cdn.example/a2">Dandadan</a></li>
</ul>''';

String? _probe() {
  try {
    QuickJsPluginRuntime(const RuntimeLimits()).dispose();
    return null;
  } catch (e) {
    return 'native QuickJS is not available in this test host ($e)';
  }
}

HttpApi _api(_Site site) => HttpApi(
      dio: Dio()..httpClientAdapter = site,
      resolver: (host) async => [InternetAddress('93.184.216.34')],
    );

Future<PluginRunOutcome> _run(
  String source,
  _Site site, {
  RuntimeLimits limits = const RuntimeLimits(),
  String function = 'getCatalog',
  Object? args,
}) {
  final api = _api(site);
  return runPluginWith(
    QuickJsPluginRuntime.new,
    PluginRunRequest(
      pluginId: 'test',
      source: source,
      function: function,
      args: args,
      limits: limits,
    ),
    http: api.handle,
  ).whenComplete(api.close);
}

Matcher _pluginError(PluginErrorCode code) => throwsA(
      isA<PluginException>().having((e) => e.code, 'code', code),
    );

void main() {
  final skip = _probe();

  group('plugin APIs in QuickJS', skip: skip, () {
    test('a scraper plugin: await http.get + HTML.parse + selectors', () async {
      final site = _Site((o) => ResponseBody.fromString(_listing, 200));
      final out = await _run('''
        module.exports = {
          getCatalog: async function () {
            const res = await http.get('https://site.example/list', { query: { page: 2 } });
            if (!res.ok) throw new Error('HTTP ' + res.status);
            return HTML.parse(res.text()).querySelectorAll('li.item').map(function (li) {
              const a = li.querySelector('a');
              return { id: li.getAttribute('data-id'), title: a.textContent.trim(), coverUrl: a.getAttribute('href') };
            });
          }
        };
      ''', site);
      expect(out.json, [
        {'id': 'a1', 'title': 'Frieren', 'coverUrl': 'https://cdn.example/a1'},
        {'id': 'a2', 'title': 'Dandadan', 'coverUrl': 'https://cdn.example/a2'},
      ]);
      expect(site.requests.single.uri.queryParameters['page'], '2');
    });

    test('POST json and response.json()', () async {
      final site = _Site((o) => ResponseBody.fromString('{"items":[{"id":"x"}]}', 200));
      final out = await _run('''
        module.exports = { getCatalog: async () => {
          const r = await http.post('https://site.example/api', { q: 'one' }, { headers: { 'X-T': '1' } });
          return r.json().items.map(i => ({ id: i.id, title: String(r.status) }));
        } };
      ''', site);
      expect(out.json, [{'id': 'x', 'title': '200'}]);
      expect(site.requests.single.method, 'POST');
      expect(site.requests.single.headers['x-t'], '1');
    });

    test('Promise.all over several requests', () async {
      final site = _Site((o) => ResponseBody.fromString(o.uri.path, 200));
      final out = await _run('''
        module.exports = { getCatalog: async () => {
          const rs = await Promise.all([1, 2, 3].map(n => http.get('https://site.example/' + n)));
          return rs.map((r, i) => ({ id: String(i), title: r.text() }));
        } };
      ''', site);
      expect(out.json, [
        {'id': '0', 'title': '/1'},
        {'id': '1', 'title': '/2'},
        {'id': '2', 'title': '/3'},
      ]);
    });

    test('a blocked request rejects with an Error that has a code', () async {
      final site = _Site((o) => ResponseBody.fromString('secret', 200));
      final out = await _run('''
        module.exports = { getCatalog: async () => {
          try { await http.get('http://127.0.0.1:8080/admin'); }
          catch (e) { return [{ id: e.code, title: e instanceof Error ? 'error' : 'other' }]; }
          return [];
        } };
      ''', site);
      expect(out.json, [{'id': 'blocked', 'title': 'error'}]);
      expect(site.requests, isEmpty);
    });

    test('an unhandled rejection is a scriptError', () async {
      final site = _Site((o) => ResponseBody.fromString('', 200));
      await expectLater(
        _run('''
          module.exports = { getCatalog: async () => { await http.get('ftp://x.example/'); return []; } };
        ''', site),
        _pluginError(PluginErrorCode.scriptError),
      );
    });

    test('a synchronous plugin still works', () async {
      final out = await _run(
        "module.exports = { getCatalog: function () { return [{ id: '1', title: 't' }]; } };",
        _Site((o) => ResponseBody.fromString('', 200)),
      );
      expect(out.json, [{'id': '1', 'title': 't'}]);
    });

    test('invalid selectors surface as catchable JS errors', () async {
      final out = await _run('''
        module.exports = { getCatalog: () => {
          const doc = HTML.parse('<p>x</p>');
          try { doc.querySelector(''); } catch (e) { return [{ id: e.code, title: 'caught' }]; }
          return [];
        } };
      ''', _Site((o) => ResponseBody.fromString('', 200)));
      expect(out.json, [{'id': 'invalid_selector', 'title': 'caught'}]);
    });

    test('waiting on the network does not trip the engine interrupt', () async {
      // The request takes 3x longer than RuntimeLimits.timeoutMs. If this
      // fails with a timeout, the engine's interrupt clock keeps running while
      // JS is idle, and timeoutMs must be raised (or the interrupt reset).
      final site = _Site((o) async {
        await Future<void>.delayed(const Duration(milliseconds: 600));
        return ResponseBody.fromString('late', 200);
      });
      final out = await _run('''
        module.exports = { getCatalog: async () => {
          const r = await http.get('https://site.example/slow');
          return [{ id: '1', title: r.text() }];
        } };
      ''', site, limits: const RuntimeLimits(timeoutMs: 200, asyncTimeoutMs: 5000));
      expect(out.json, [{'id': '1', 'title': 'late'}]);
    });

    test('a promise that never settles hits the run budget', () async {
      await expectLater(
        _run(
          'module.exports = { getCatalog: () => new Promise(() => {}) };',
          _Site((o) => ResponseBody.fromString('', 200)),
          limits: const RuntimeLimits(asyncTimeoutMs: 300),
        ),
        _pluginError(PluginErrorCode.timeout),
      );
    });

    test('an endless synchronous loop is interrupted', () async {
      await expectLater(
        _run(
          'module.exports = { getCatalog: () => { while (true) {} } };',
          _Site((o) => ResponseBody.fromString('', 200)),
          limits: const RuntimeLimits(timeoutMs: 200),
        ),
        _pluginError(PluginErrorCode.timeout),
      );
    });

    test('plugins cannot reach the raw bridge or rewrite the APIs', () async {
      final out = await _run('''
        module.exports = { getCatalog: () => {
          let frozen = false;
          try { globalThis.http = 1; } catch (e) {}
          frozen = typeof http === 'object' && typeof http.get === 'function';
          return [{ id: typeof sendMessage, title: String(frozen) }];
        } };
      ''', _Site((o) => ResponseBody.fromString('', 200)));
      expect(out.json, [{'id': 'undefined', 'title': 'true'}]);
    });

    test('without a transport there is no http global (HTML still works)',
        () async {
      final out = await runPluginWith(
        QuickJsPluginRuntime.new,
        const PluginRunRequest(
          pluginId: 'test',
          source: '''
            module.exports = { getCatalog: () => [{
              id: typeof http,
              title: HTML.parse('<b>hi</b>').querySelector('b').textContent
            }] };
          ''',
        ),
      );
      expect(out.json, [{'id': 'undefined', 'title': 'hi'}]);
    });

    test('capability functions receive their argument as a real object',
        () async {
      final out = await _run('''
        module.exports = {
          search: async (p) => ({
            items: [{ id: String(p.page), title: p.query + '|' + typeof p.page }],
            hasNext: p.page < 3,
          }),
        };
      ''', _Site((o) => ResponseBody.fromString('', 200)),
          function: 'search', args: {'query': 'one piece', 'page': 2});
      expect(out.json, {
        'items': [
          {'id': '2', 'title': 'one piece|number'},
        ],
        'hasNext': true,
      });
    });

    test('arguments are data, never code', () async {
      const hostile = "'); globalThis.pwned = 1; (' \" \\ \n \u2028 \${x} `y`";
      final out = await _run('''
        module.exports = {
          search: (p) => [{ id: String(typeof globalThis.pwned), title: p.query }],
        };
      ''', _Site((o) => ResponseBody.fromString('', 200)),
          function: 'search', args: {'query': hostile});
      expect(out.json, [
        {'id': 'undefined', 'title': hostile},
      ]);
    });

    test('a missing capability function is functionMissing, naming it',
        () async {
      await expectLater(
        _run('module.exports = { getCatalog: () => [] };',
            _Site((o) => ResponseBody.fromString('', 200)),
            function: 'getDetail', args: {'id': 'x'}),
        throwsA(isA<PluginException>()
            .having((e) => e.code, 'code', PluginErrorCode.functionMissing)
            .having((e) => e.message, 'message', contains('getDetail'))),
      );
    });

    test('a function called with args null still works (getCatalog)',
        () async {
      final out = await _run(
        'module.exports = { getCatalog: (p) => [{ id: String(p), title: "t" }] };',
        _Site((o) => ResponseBody.fromString('', 200)),
      );
      expect(out.json, [
        {'id': 'null', 'title': 't'},
      ]);
    });

    test('through IsolateExecutor: http is relayed to the main isolate',
        () async {
      final site = _Site((o) => ResponseBody.fromString(_listing, 200));
      final executor = IsolateExecutor(httpApiFactory: () => _api(site));
      final out = await executor.run(const PluginRunRequest(
        pluginId: 'test',
        source: '''
          module.exports = { getCatalog: async () => {
            const r = await http.get('https://site.example/list');
            host.log('fetched ' + r.status);
            return HTML.parse(r.text()).querySelectorAll('li').map(li => ({
              id: li.getAttribute('data-id'), title: li.textContent.trim()
            }));
          } };
        ''',
      ));
      expect(out.json, [
        {'id': 'a1', 'title': 'Frieren'},
        {'id': 'a2', 'title': 'Dandadan'},
      ]);
      expect(out.logs, ['fetched 200']);
      expect(site.requests.length, 1);
    });

    test('through IsolateExecutor without a factory: no network', () async {
      final out = await IsolateExecutor().run(const PluginRunRequest(
        pluginId: 'test',
        source: 'module.exports = { getCatalog: () => [{ id: typeof http, title: "x" }] };',
      ));
      expect(out.json, [{'id': 'undefined', 'title': 'x'}]);
    });
  });

}
