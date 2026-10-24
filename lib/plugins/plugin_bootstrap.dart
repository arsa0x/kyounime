/// Builds the JavaScript that runs once per engine, before the plugin, and
/// defines the globals plugins can use: `host`, and (when enabled) `http` and
/// `HTML`.
///
/// Everything talks to Dart through ONE captured reference to the engine's raw
/// `sendMessage`; the global is deleted right after this script runs, so plugin
/// code can only reach the fixed channels wired up below. The exposed objects
/// are frozen and non-configurable.
///
/// Channels (JS -> Dart), all taking and returning JSON text:
///   host.<fn>   fire-and-forget (see PluginHost.functions)
///   api.http    returns a Promise  -> {"ok":true,"response":{...}} | {"ok":false,"error":{...}}
///   api.html    returns synchronously -> {"v":...} | {"e":{...}}
String buildHostBootstrap({
  required Iterable<String> functions,
  required bool http,
  required bool html,
}) {
  return _template
      .replaceFirst(
        '__HOST_FUNCTIONS__',
        functions.map((n) => "'$n'").join(','),
      )
      .replaceFirst('__HTTP__', '$http')
      .replaceFirst('__HTML__', '$html');
}

const String _template = r'''
(function (send) {
  'use strict';
  var parse = JSON.parse, stringify = JSON.stringify;
  var freeze = Object.freeze, define = Object.defineProperty;
  var hasOwn = Object.prototype.hasOwnProperty;
  var root = globalThis;

  function reply(raw) { return typeof raw === 'string' ? parse(raw) : raw; }
  function fail(e) {
    var err = new Error(String(e && e.message));
    err.code = String(e && e.code);
    throw err;
  }
  function merge(a, b) {
    var o = {}, k;
    if (a && typeof a === 'object') {
      for (k in a) { if (hasOwn.call(a, k)) o[k] = a[k]; }
    }
    for (k in b) { o[k] = b[k]; }
    return o;
  }

  var h = {};
  [__HOST_FUNCTIONS__].forEach(function (n) {
    h[n] = function (m) { send('host.' + n, String(m)); };
  });
  define(root, 'host', { value: freeze(h) });

  if (__HTTP__) {
    var request = async function (opts) {
      if (opts === null || typeof opts !== 'object') {
        throw new TypeError('http.request: options must be an object');
      }
      var env = reply(await send('api.http', stringify(opts)));
      if (!env.ok) fail(env.error);
      var r = env.response;
      return freeze({
        status: r.status,
        statusText: r.statusText,
        ok: r.status >= 200 && r.status < 300,
        url: r.url,
        headers: freeze(r.headers),
        text: function () { return r.body; },
        json: function () { return parse(r.body); }
      });
    };
    define(root, 'http', {
      value: freeze({
        request: request,
        get: function (url, opts) {
          return request(merge(opts, { method: 'GET', url: url }));
        },
        post: function (url, body, opts) {
          var q = merge(opts, { method: 'POST', url: url });
          if (typeof body === 'string') q.body = body;
          else if (body !== undefined && body !== null) q.json = body;
          return request(q);
        }
      })
    });
  }

  if (__HTML__) {
    var call = function (op, args) {
      args.op = op;
      var env = reply(send('api.html', stringify(args)));
      if (env.e) fail(env.e);
      return env.v;
    };
    var HtmlNode = function (id) { define(this, '_id', { value: id }); };
    var proto = HtmlNode.prototype;
    proto.querySelector = function (selector) {
      var id = call('query', { id: this._id, selector: String(selector), all: false });
      return id === null ? null : new HtmlNode(id);
    };
    proto.querySelectorAll = function (selector) {
      return call('query', { id: this._id, selector: String(selector), all: true })
        .map(function (id) { return new HtmlNode(id); });
    };
    proto.getAttribute = function (name) {
      return call('attr', { id: this._id, name: String(name) });
    };
    [['textContent', 'text'], ['innerHTML', 'inner'], ['outerHTML', 'outer']]
      .forEach(function (p) {
        define(proto, p[0], {
          enumerable: true,
          get: function () { return call(p[1], { id: this._id }); }
        });
      });
    freeze(proto);
    define(root, 'HTML', {
      value: freeze({
        parse: function (source) {
          if (typeof source !== 'string') {
            throw new TypeError('HTML.parse: expected a string');
          }
          return new HtmlNode(call('parse', { html: source }));
        }
      })
    });
  }
})(globalThis.sendMessage);
delete globalThis.sendMessage;
''';
