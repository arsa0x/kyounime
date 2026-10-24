import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:kyounime/plugins/plugin_html.dart';

const _page = '''
<!doctype html>
<html><head><title>List</title></head>
<body>
  <ul id="list">
    <li class="item" data-id="1"><a href="/watch/1" class="t">Frieren &amp; friends</a></li>
    <li class="item hot" data-id="2"><a href="/watch/2" class="t">  Dandadan  </a></li>
    <li class="item" data-id="3"><a href="https://cdn.example/3">Spy x Family</a></li>
  </ul>
  <p>Hello <b>big</b> world</p>
</body></html>
''';

/// Thin test client for the wire protocol.
class Client {
  Client([HtmlApi? api]) : api = api ?? HtmlApi();
  final HtmlApi api;

  Object? v(Map<String, Object?> request) {
    final r = jsonDecode(api.handle(jsonEncode(request))) as Map;
    expect(r.containsKey('e'), false, reason: '$r');
    return r['v'];
  }

  String error(Map<String, Object?> request) {
    final r = jsonDecode(api.handle(jsonEncode(request))) as Map;
    expect(r.containsKey('v'), false, reason: '$r');
    return (r['e'] as Map)['code'] as String;
  }

  int parse(String html) => v({'op': 'parse', 'html': html})! as int;
  int? one(int id, String selector) =>
      v({'op': 'query', 'id': id, 'selector': selector, 'all': false}) as int?;
  List<int> all(int id, String selector) => (v({
        'op': 'query',
        'id': id,
        'selector': selector,
        'all': true,
      })! as List)
          .cast<int>();
  String text(int id) => v({'op': 'text', 'id': id})! as String;
  String? attr(int id, String name) =>
      v({'op': 'attr', 'id': id, 'name': name}) as String?;
}

void main() {
  late Client c;
  late int doc;
  setUp(() {
    c = Client();
    doc = c.parse(_page);
  });

  group('querySelector / querySelectorAll', () {
    test('type, class and id selectors', () {
      expect(c.all(doc, 'li').length, 3);
      expect(c.all(doc, '.item').length, 3);
      expect(c.all(doc, 'li.hot').length, 1);
      expect(c.one(doc, '#list'), isNotNull);
    });

    test('querySelector returns null on a miss; querySelectorAll returns []',
        () {
      expect(c.one(doc, '.missing'), isNull);
      expect(c.all(doc, '.missing'), isEmpty);
    });

    test('results are in document order', () {
      final ids = c.all(doc, 'li.item');
      expect(ids.map((id) => c.attr(id, 'data-id')), ['1', '2', '3']);
    });

    test('combinators, attribute and structural selectors', () {
      expect(c.all(doc, 'ul > li > a.t').length, 2);
      expect(c.all(doc, '#list a').length, 3);
      expect(c.all(doc, 'a[href^="/watch"]').length, 2);
      expect(c.all(doc, 'a[href*="cdn"]').length, 1);
      expect(c.all(doc, 'li:not(.hot)').length, 2);
      expect(c.attr(c.one(doc, 'li:nth-child(2)')!, 'data-id'), '2');
      expect(c.attr(c.one(doc, 'li:first-child')!, 'data-id'), '1');
      expect(c.all(doc, 'li[data-id], p').length, 4);
    });

    test('scoped queries only search inside the element', () {
      final second = c.one(doc, 'li.hot')!;
      expect(c.all(second, 'a').length, 1);
      expect(c.attr(c.one(second, 'a')!, 'href'), '/watch/2');
      expect(c.one(second, 'p'), isNull);
    });

    test('the same element always maps to the same handle', () {
      expect(c.one(doc, 'li.hot'), c.one(doc, 'li.hot'));
      expect(c.all(doc, 'li')[1], c.one(doc, 'li.hot'));
    });

    test('empty selectors are rejected', () {
      for (final bad in ['', '   ']) {
        expect(
          c.error({'op': 'query', 'id': doc, 'selector': bad, 'all': true}),
          'invalid_selector',
        );
      }
    });

    test('malformed or unsupported selectors never throw out of the host', () {
      // How package:html reports these (error vs. no match) is its business;
      // the contract here is a well-formed reply, and invalid_selector if it
      // is an error.
      for (final bad in ['li[', ':has(a)', '>>', '#', 'a:unknown-pseudo']) {
        final reply = jsonDecode(c.api.handle(jsonEncode(
          {'op': 'query', 'id': doc, 'selector': bad, 'all': true},
        ))) as Map;
        if (reply.containsKey('e')) {
          expect((reply['e'] as Map)['code'], 'invalid_selector', reason: bad);
        } else {
          expect(reply['v'], isA<List>(), reason: bad);
        }
      }
    });
  });

  group('textContent, attributes, markup', () {
    test('textContent concatenates descendants and decodes entities', () {
      final first = c.one(doc, 'li a')!;
      expect(c.text(first), 'Frieren & friends');
      expect(c.text(c.one(doc, 'p')!), 'Hello big world');
      expect(c.text(c.one(doc, 'li.hot a')!), '  Dandadan  ');
    });

    test('document textContent covers the page', () {
      expect(c.text(doc), contains('Spy x Family'));
    });

    test('getAttribute', () {
      final a = c.one(doc, 'li.hot a')!;
      expect(c.attr(a, 'href'), '/watch/2');
      expect(c.attr(a, 'HREF'), '/watch/2'); // names are case-insensitive
      expect(c.attr(a, 'nope'), isNull);
      expect(c.attr(c.one(doc, 'li.hot')!, 'class'), 'item hot');
    });

    test('innerHTML and outerHTML', () {
      final p = c.one(doc, 'p')!;
      expect(c.v({'op': 'inner', 'id': p}), 'Hello <b>big</b> world');
      expect(c.v({'op': 'outer', 'id': p}), '<p>Hello <b>big</b> world</p>');
    });

    test('tolerates broken markup like a browser would', () {
      final d = c.parse('<ul><li>one<li>two<li>three</ul>');
      expect(c.all(d, 'li').length, 3);
      expect(c.parse(''), isNot(d));
    });
  });

  group('safety', () {
    test('unknown, negative and non-integer handles are rejected', () {
      for (final id in [999, -1, 1.5, '1', null]) {
        expect(c.error({'op': 'text', 'id': id}), 'invalid_handle',
            reason: '$id');
      }
    });

    test('malformed requests are rejected', () {
      expect(c.error({'op': 'nope'}), 'invalid_request');
      expect(c.error({'op': 'parse', 'html': 5}), 'invalid_request');
      expect(c.error({'op': 'attr', 'id': doc, 'name': 5}), 'invalid_request');
      expect(jsonDecode(c.api.handle('not json'))['e']['code'],
          'invalid_request');
      expect(jsonDecode(c.api.handle(null))['e']['code'], 'invalid_request');
    });

    test('accepts an already-decoded map as well as JSON text', () {
      final r = jsonDecode(c.api.handle({'op': 'parse', 'html': '<p>x'})) as Map;
      expect(r['v'], isA<int>());
    });

    test('input size, document count, selector length and handle count are capped',
        () {
      final small = Client(HtmlApi(
        limits: const HtmlLimits(
          maxInputChars: 40,
          maxDocuments: 2,
          maxSelectorChars: 8,
          maxHandles: 4,
        ),
      ));
      expect(small.error({'op': 'parse', 'html': '<p>${'x' * 50}</p>'}),
          'too_large');
      final d = small.parse('<ul><li>1<li>2<li>3<li>4</ul>');
      small.parse('<p>b');
      expect(small.error({'op': 'parse', 'html': '<p>c'}), 'limit');
      expect(
        small.error({'op': 'query', 'id': d, 'selector': 'x' * 9, 'all': false}),
        'invalid_selector',
      );
      // 2 handles are taken by the documents, so the 3rd <li> overflows the 4.
      expect(
        small.error({'op': 'query', 'id': d, 'selector': 'li', 'all': true}),
        'limit',
      );
    });
  });
}
