import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/plugins/models.dart';
import 'package:kyounime/plugins/plugin_executor.dart';
import 'package:kyounime/plugins/plugin_manager.dart';
import 'package:kyounime/plugins/plugin_repository.dart';
import 'package:kyounime/plugins/plugin_validator.dart';

const validator = PluginValidator();

Matcher invalid(PluginErrorCode code, [Object? message]) => throwsA(
      isA<PluginException>()
          .having((e) => e.code, 'code', code)
          .having((e) => e.message, 'message', message ?? isNotEmpty),
    );

Matcher invalidResponse([Object? message]) =>
    invalid(PluginErrorCode.invalidResponse, message);

Map<String, dynamic> manifestJson([Object? capabilities = _absent]) => {
      'id': 'demo',
      'name': 'Demo',
      'version': '1.0.0',
      'apiVersion': 1,
      'entry': 'index.js',
      if (!identical(capabilities, _absent)) 'capabilities': capabilities,
    };
const Object _absent = Object();

void main() {
  group('manifest capabilities', () {
    test('absent means catalog only (plugins from before capabilities)', () {
      final m = validator.validateManifestMap(manifestJson());
      expect(m.capabilities, {PluginCapability.catalog});
      expect(m.supports(PluginCapability.catalog), true);
      expect(m.supports(PluginCapability.search), false);
    });

    test('declared capabilities are parsed', () {
      final m = validator.validateManifestMap(
        manifestJson(['search', 'detail', 'streams', 'resolve', 'search']),
      );
      expect(m.capabilities, {
        PluginCapability.search,
        PluginCapability.detail,
        PluginCapability.streams,
        PluginCapability.resolve,
      });
    });

    test('unknown names are ignored so newer plugins still load', () {
      final m = validator.validateManifestMap(
        manifestJson(['trending', 'teleport']),
      );
      expect(m.capabilities, {PluginCapability.trending});
    });

    test('browseCapabilities lists the tabs in display order', () {
      final m = validator.validateManifestMap(
        manifestJson(['completed', 'search', 'trending', 'catalog']),
      );
      expect(m.browseCapabilities, [
        PluginCapability.catalog,
        PluginCapability.trending,
        PluginCapability.completed,
      ]);
    });

    test('rejects empty, unknown-only, malformed and inconsistent lists', () {
      for (final bad in <Object>[
        <String>[],
        ['teleport'],
        'search',
        {'search': true},
        [1],
        ['resolve'], // resolve needs streams
        List.filled(33, 'search'),
      ]) {
        expect(
          () => validator.validateManifestMap(manifestJson(bad)),
          invalid(PluginErrorCode.invalidManifest),
          reason: '$bad',
        );
      }
    });

    test('every capability maps to a distinct, valid JS function name', () {
      final names = PluginCapability.values.map((c) => c.function).toSet();
      expect(names.length, PluginCapability.values.length);
      for (final c in PluginCapability.values) {
        expect(RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(c.function), true);
        expect(PluginCapability.byKey[c.key], c);
      }
    });
  });

  group('validatePage', () {
    test('accepts { items, hasNext }', () {
      final page = validator.validatePage({
        'items': [
          {'id': '1', 'title': 'One', 'coverUrl': 'https://x.example/1.jpg'},
        ],
        'hasNext': true,
      }, 'search');
      expect(page.items.single.title, 'One');
      expect(page.hasNext, true);
    });

    test('accepts a bare array (no next page) and a missing hasNext', () {
      final item = {'id': '1', 'title': 'One'};
      expect(validator.validatePage([item], 'search').hasNext, false);
      expect(validator.validatePage({'items': [item]}, 'search').hasNext, false);
    });

    test('rejects other shapes and says which function misbehaved', () {
      expect(() => validator.validatePage('x', 'getTrending'),
          invalidResponse(contains('getTrending()')));
      expect(() => validator.validatePage({'items': 'x'}, 'search'),
          invalidResponse(contains('search()')));
      expect(
        () => validator.validatePage({'items': [], 'hasNext': 'yes'}, 'search'),
        invalidResponse(contains('hasNext')),
      );
      expect(
        () => validator.validatePage([
          {'id': '1', 'title': 'ok'},
          {'id': 'x' * 129, 'title': 't'},
        ], 'search'),
        invalidResponse('Catalog item #1: "id" is too long.'),
      );
    });

    test('is limited to ${PluginValidator.maxCatalogItems} items', () {
      final items = List.generate(
        PluginValidator.maxCatalogItems + 1,
        (i) => {'id': '$i', 'title': 't'},
      );
      expect(() => validator.validatePage(items, 'search'),
          invalidResponse(contains('the limit is')));
    });
  });

  group('validateCatalog keeps its original messages', () {
    test('errors', () {
      expect(() => validator.validateCatalog({}),
          invalidResponse(contains('getCatalog() must return an array')));
      expect(() => validator.validateCatalog([1]),
          invalidResponse('Catalog item #0 is not an object.'));
      expect(() => validator.validateCatalog([{'id': 'a'}]),
          invalidResponse('Catalog item #0 is missing a string "title".'));
      expect(() => validator.validateCatalog([{'title': 'a'}]),
          invalidResponse('Catalog item #0 is missing a string "id".'));
      expect(
        () => validator.validateCatalog([
          {'id': 'a', 'title': 't', 'coverUrl': 'javascript:alert(1)'},
        ]),
        invalidResponse('Catalog item #0: "coverUrl" must be an http(s) URL.'),
      );
    });

    test('empty cover becomes null', () {
      final items = validator.validateCatalog([
        {'id': 'a', 'title': 't', 'coverUrl': ''},
      ]);
      expect(items.single.coverUrl, isNull);
    });
  });

  group('validateDetail', () {
    test('full object', () {
      final d = validator.validateDetail({
        'id': 'a1',
        'title': 'Frieren',
        'description': 'Elf mage.',
        'coverUrl': 'https://x.example/c.jpg',
        'genres': ['Fantasy', 'Adventure'],
        'status': 'Ongoing',
        'episodes': [
          {'id': 'e1', 'title': 'Episode 1'},
          {'id': 'e2', 'title': 'Episode 2'},
        ],
      });
      expect(d.item.title, 'Frieren');
      expect(d.item.coverUrl, 'https://x.example/c.jpg');
      expect(d.genres, ['Fantasy', 'Adventure']);
      expect(d.status, 'Ongoing');
      expect(d.episodes.map((e) => e.id), ['e1', 'e2']);
    });

    test('only id and title are required', () {
      final d = validator.validateDetail({'id': 'a', 'title': 't'});
      expect(d.genres, isEmpty);
      expect(d.episodes, isEmpty);
      expect(d.status, isNull);
    });

    test('rejects bad shapes', () {
      for (final bad in <Object?>[
        null,
        [],
        {'title': 't'},
        {'id': 'a', 'title': 't', 'genres': 'x'},
        {'id': 'a', 'title': 't', 'genres': [1]},
        {'id': 'a', 'title': 't', 'genres': List.filled(51, 'g')},
        {'id': 'a', 'title': 't', 'status': 5},
        {'id': 'a', 'title': 't', 'episodes': {}},
        {'id': 'a', 'title': 't', 'episodes': [1]},
        {'id': 'a', 'title': 't', 'episodes': [{'id': 'e'}]},
        {
          'id': 'a',
          'title': 't',
          'episodes': List.generate(
            PluginValidator.maxEpisodes + 1,
            (i) => {'id': '$i', 'title': 't'},
          ),
        },
      ]) {
        expect(() => validator.validateDetail(bad), invalidResponse(),
            reason: '$bad');
      }
    });
  });

  group('validateStreams / validateResolved', () {
    test('sources keep id, label, url and extra', () {
      final sources = validator.validateStreams([
        {
          'id': 's1',
          'label': '720p',
          'url': 'https://cdn.example/v.m3u8',
          'extra': {'token': 'abc', 'n': [1, 2]},
        },
        {'id': 's2', 'label': 'Mirror'},
      ]);
      expect(sources.first.url, 'https://cdn.example/v.m3u8');
      expect(sources.first.extra, {'token': 'abc', 'n': [1, 2]});
      expect(sources.last.url, isNull);
      expect(sources.first.toJson()['extra'], {'token': 'abc', 'n': [1, 2]});
    });

    test('rejects bad sources', () {
      for (final bad in <Object?>[
        {},
        [1],
        [{'id': 's'}],
        [{'label': 'l'}],
        [{'id': 's', 'label': 'l', 'url': 'javascript:alert(1)'}],
        [{'id': 's', 'label': 'l', 'url': 'file:///etc/passwd'}],
        [
          {'id': 's', 'label': 'l', 'extra': 'x' * PluginValidator.maxExtraBytes},
        ],
        List.generate(
          PluginValidator.maxStreamSources + 1,
          (i) => {'id': '$i', 'label': 'l'},
        ),
      ]) {
        expect(() => validator.validateStreams(bad), invalidResponse(),
            reason: '$bad');
      }
    });

    test('resolved stream', () {
      final r = validator.validateResolved({
        'url': 'https://cdn.example/v.m3u8',
        'type': 'hls',
        'headers': {'Referer': 'https://site.example/'},
      });
      expect(r.url, 'https://cdn.example/v.m3u8');
      expect(r.type, 'hls');
      expect(r.headers, {'Referer': 'https://site.example/'});
      expect(validator.validateResolved({'url': 'http://a.example/x'}).headers,
          isEmpty);
    });

    test('rejects bad resolved streams', () {
      for (final bad in <Object?>[
        null,
        [],
        {},
        {'url': 'ftp://x.example/v'},
        {'url': 'https://x.example/v', 'type': 'x' * 17},
        {'url': 'https://x.example/v', 'headers': []},
        {
          'url': 'https://x.example/v',
          'headers': {'X': 'a\r\nEvil: 1'},
        },
        {
          'url': 'https://x.example/v',
          'headers': {'bad name': 'v'},
        },
        {
          'url': 'https://x.example/v',
          'headers': {
            for (var i = 0; i <= PluginValidator.maxStreamHeaders; i++)
              'H$i': 'v',
          },
        },
      ]) {
        expect(() => validator.validateResolved(bad), invalidResponse(),
            reason: '$bad');
      }
    });
  });

  group('PluginManager capability gate', () {
    late FakeExecutor executor;
    late PluginManager manager;
    final logs = <String>[];

    PluginManifest manifestWith(Set<PluginCapability> caps) => PluginManifest(
          id: 'demo',
          name: 'Demo',
          version: '1.0.0',
          apiVersion: 1,
          entry: 'index.js',
          capabilities: caps,
        );

    setUp(() {
      logs.clear();
      executor = FakeExecutor();
      manager = PluginManager(
        repository: FakeRepository(),
        executor: executor,
        onPluginLog: (id, line) => logs.add('$id: $line'),
      );
    });

    final page = {
      'items': [
        {'id': '1', 'title': 'One'},
      ],
      'hasNext': true,
    };

    test('search sends { query, page } to search()', () async {
      executor.json = page;
      final result = await manager.search(
        manifestWith({PluginCapability.search}),
        '  one piece ',
        page: 3,
      );
      expect(result.items.single.id, '1');
      expect(result.hasNext, true);
      final request = executor.requests.single;
      expect(request.function, 'search');
      expect(request.args, {'query': 'one piece', 'page': 3});
      expect(request.pluginId, 'demo');
      expect(logs, ['demo: from-plugin']);
    });

    test('search clamps the query length and page number', () async {
      executor.json = page;
      await manager.search(
        manifestWith({PluginCapability.search}),
        'x' * 500,
        page: -4,
      );
      final args = executor.requests.single.args as Map;
      expect((args['query'] as String).length, PluginManager.maxQueryLength);
      expect(args['page'], 1);
    });

    test('an empty query is a programming error, not a plugin call', () async {
      await expectLater(
        manager.search(manifestWith({PluginCapability.search}), '  '),
        throwsArgumentError,
      );
      expect(executor.requests, isEmpty);
    });

    test('each list capability calls its own function', () async {
      executor.json = page;
      final m = manifestWith({
        PluginCapability.trending,
        PluginCapability.ongoing,
        PluginCapability.completed,
      });
      await manager.trending(m);
      await manager.ongoing(m, page: 2);
      await manager.completed(m, page: 5);
      await manager.browse(m, PluginCapability.ongoing, page: 7);
      expect(executor.requests.map((r) => r.function),
          ['getTrending', 'getOngoing', 'getCompleted', 'getOngoing']);
      expect(executor.requests.map((r) => r.args),
          [{'page': 1}, {'page': 2}, {'page': 5}, {'page': 7}]);
    });

    test('browse(catalog) wraps getCatalog() and browse rejects non-lists',
        () async {
      executor.json = [
        {'id': '1', 'title': 'One'},
      ];
      final m = manifestWith({PluginCapability.catalog, PluginCapability.search});
      final result = await manager.browse(m, PluginCapability.catalog);
      expect(result.items.single.title, 'One');
      expect(result.hasNext, false);
      expect(executor.requests.single.function, 'getCatalog');
      expect(executor.requests.single.args, isNull);
      await expectLater(
        manager.browse(m, PluginCapability.search),
        throwsArgumentError,
      );
    });

    test('calling an undeclared capability never runs plugin code', () async {
      final m = manifestWith({PluginCapability.catalog});
      for (final call in <Future<Object?> Function()>[
        () => manager.search(m, 'x'),
        () => manager.trending(m),
        () => manager.ongoing(m),
        () => manager.completed(m),
        () => manager.detail(m, 'id'),
        () => manager.streams(m, 'id'),
        () => manager.browse(m, PluginCapability.trending),
        () => manager.resolve(m, const StreamSource(id: 's', label: 'l')),
      ]) {
        await expectLater(
          call(),
          throwsA(isA<PluginException>().having(
              (e) => e.code, 'code', PluginErrorCode.capabilityUnsupported)),
        );
      }
      expect(executor.requests, isEmpty);
    });

    test('detail, streams and resolve pass their arguments', () async {
      final m = manifestWith({
        PluginCapability.detail,
        PluginCapability.streams,
        PluginCapability.resolve,
      });

      executor.json = {'id': 'a', 'title': 'A', 'episodes': []};
      final detail = await manager.detail(m, 'a');
      expect(detail.item.title, 'A');

      executor.json = [
        {'id': 's1', 'label': '720p', 'extra': {'t': 1}},
      ];
      final sources = await manager.streams(m, 'ep1');

      executor.json = {'url': 'https://cdn.example/v.mp4', 'type': 'mp4'};
      final stream = await manager.resolve(m, sources.single);
      expect(stream.type, 'mp4');

      expect(executor.requests.map((r) => r.function),
          ['getDetail', 'getStreams', 'resolveStream']);
      expect(executor.requests.map((r) => r.args), [
        {'id': 'a'},
        {'id': 'ep1'},
        {
          'source': {'id': 's1', 'label': '720p', 'url': null, 'extra': {'t': 1}},
        },
      ]);
    });

    test('without "resolve", a source that has a url is used as it is',
        () async {
      final m = manifestWith({PluginCapability.streams});
      final stream = await manager.resolve(
        m,
        const StreamSource(id: 's', label: 'l', url: 'https://cdn.example/v.mp4'),
      );
      expect(stream.url, 'https://cdn.example/v.mp4');
      expect(executor.requests, isEmpty);

      await expectLater(
        manager.resolve(m, const StreamSource(id: 's', label: 'l')),
        throwsA(isA<PluginException>().having(
            (e) => e.code, 'code', PluginErrorCode.capabilityUnsupported)),
      );
    });

    test('plugin output is validated per capability', () async {
      final m = manifestWith({PluginCapability.search});
      executor.json = 'not a page';
      await expectLater(manager.search(m, 'x'), invalidResponse());
      executor.json = {
        'items': [
          {'id': 'x'},
        ],
      };
      await expectLater(manager.search(m, 'x'), invalidResponse());
    });
  });
}

class FakeExecutor implements PluginExecutor {
  Object? json;
  final List<PluginRunRequest> requests = [];

  @override
  Future<PluginRunOutcome> run(PluginRunRequest request) async {
    requests.add(request);
    return PluginRunOutcome(json, const ['from-plugin']);
  }
}

/// Only readEntrySource is used by the manager's capability calls. (If
/// PluginRepository is declared `final`, extract a small interface instead.)
class FakeRepository extends PluginRepository {
  FakeRepository()
      : super(
          assetLoader: (_) async => '',
          rootProvider: () async => Directory.systemTemp,
        );

  @override
  Future<String> readEntrySource(PluginManifest manifest) async =>
      'module.exports = {};';
}
