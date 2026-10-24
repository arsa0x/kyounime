import 'dart:collection';
import 'dart:convert';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

/// Per-run limits for the `HTML` API.
class HtmlLimits {
  const HtmlLimits({
    this.maxInputChars = 2 * 1024 * 1024,
    this.maxDocuments = 16,
    this.maxHandles = 100000,
    this.maxSelectorChars = 512,
  });

  final int maxInputChars;
  final int maxDocuments;
  final int maxHandles;
  final int maxSelectorChars;
}

class _HtmlError implements Exception {
  const _HtmlError(this.code, this.message);
  final String code;
  final String message;
}

/// The host side of the plugin `HTML` global.
///
/// Parsed documents and elements stay in Dart; JavaScript only holds integer
/// handles, so a plugin can never reach a Dart object, only the operations
/// below. One instance serves one plugin run and is dropped with it.
///
/// Wire format: [handle] takes `{"op": ..., ...}` (a decoded map or JSON text)
/// and returns JSON text, either `{"v": <value>}` or
/// `{"e": {"code": ..., "message": ...}}`. It never throws.
///
/// Selectors are whatever `package:html` supports (CSS3 selectors: type, class,
/// id, attribute operators, combinators, `:not`, `:first-child`,
/// `:nth-child` ...). Unsupported ones (for example `:has`) are reported as
/// `invalid_selector`.
class HtmlApi {
  HtmlApi({this.limits = const HtmlLimits()});

  final HtmlLimits limits;
  final List<Node> _nodes = [];
  final HashMap<Node, int> _ids = HashMap.identity();
  int _documents = 0;

  String handle(Object? args) {
    try {
      return jsonEncode({'v': _dispatch(args)});
    } on _HtmlError catch (e) {
      return jsonEncode({
        'e': {'code': e.code, 'message': e.message},
      });
    } catch (_) {
      return jsonEncode({
        'e': {'code': 'internal', 'message': 'HTML operation failed.'},
      });
    }
  }

  Object? _dispatch(Object? args) {
    final Object? decoded;
    if (args is String) {
      try {
        decoded = jsonDecode(args);
      } on FormatException {
        throw const _HtmlError('invalid_request', 'Malformed request.');
      }
    } else {
      decoded = args;
    }
    if (decoded is! Map) {
      throw const _HtmlError('invalid_request', 'Malformed request.');
    }
    switch (decoded['op']) {
      case 'parse':
        return _parse(decoded['html']);
      case 'query':
        return _query(decoded);
      case 'text':
        final n = _node(decoded['id']);
        return n is Document ? (n.documentElement?.text ?? '') : (n.text ?? '');
      case 'inner':
        final n = _node(decoded['id']);
        if (n is Element) return n.innerHtml;
        if (n is Document) return n.documentElement?.innerHtml ?? '';
        return '';
      case 'outer':
        return (_node(decoded['id']) as Element).outerHtml;
      case 'attr':
        final n = _node(decoded['id']);
        final name = decoded['name'];
        if (name is! String) {
          throw const _HtmlError(
            'invalid_request',
            'Attribute name must be a string.',
          );
        }
        return n is Element ? n.attributes[name.toLowerCase()] : null;
      default:
        throw const _HtmlError('invalid_request', 'Unknown HTML operation.');
    }
  }

  int _parse(Object? source) {
    if (source is! String) {
      throw const _HtmlError('invalid_request', 'HTML must be a string.');
    }
    if (source.length > limits.maxInputChars) {
      throw _HtmlError(
        'too_large',
        'HTML is larger than ${limits.maxInputChars ~/ 1024} KiB.',
      );
    }
    if (_documents >= limits.maxDocuments) {
      throw _HtmlError(
        'limit',
        'Too many documents (limit ${limits.maxDocuments} per run).',
      );
    }
    _documents++;
    return _handleFor(html_parser.parse(source));
  }

  Object? _query(Map<dynamic, dynamic> req) {
    final scope = _node(req['id']);
    final selector = req['selector'];
    if (selector is! String ||
        selector.trim().isEmpty ||
        selector.length > limits.maxSelectorChars) {
      throw const _HtmlError(
        'invalid_selector',
        'Selector must be a non-empty string of reasonable length.',
      );
    }
    final bool all = req['all'] == true;
    try {
      if (all) {
        final List<Element> found = scope is Document
            ? scope.querySelectorAll(selector)
            : (scope as Element).querySelectorAll(selector);
        return [for (final e in found) _handleFor(e)];
      }
      final Element? found = scope is Document
          ? scope.querySelector(selector)
          : (scope as Element).querySelector(selector);
      return found == null ? null : _handleFor(found);
    } on _HtmlError {
      rethrow;
    } catch (_) {
      throw const _HtmlError(
        'invalid_selector',
        'Invalid or unsupported CSS selector.',
      );
    }
  }

  int _handleFor(Node node) {
    final existing = _ids[node];
    if (existing != null) return existing;
    if (_nodes.length >= limits.maxHandles) {
      throw _HtmlError(
        'limit',
        'Too many nodes referenced (limit ${limits.maxHandles} per run).',
      );
    }
    _nodes.add(node);
    return _ids[node] = _nodes.length - 1;
  }

  Node _node(Object? id) {
    final index = id is num && id == id.toInt() ? id.toInt() : -1;
    if (index < 0 || index >= _nodes.length) {
      throw const _HtmlError('invalid_handle', 'Unknown node.');
    }
    return _nodes[index];
  }
}
