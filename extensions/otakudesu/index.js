// KyouNime Otakudesu source plugin (Plugin API v1).
// Ported from packages/kyounime_scraper/lib/sources/otakudesu_source.dart.
// Keep source-specific parsing here; the Flutter host owns UI and playback.

var BASE = 'https://otakudesu.blog';
var AJAX = BASE + '/wp-admin/admin-ajax.php';
var NONCE_ACTION = 'aa1208d27f29ca340c92c66d1926f13f';
var RESOLVE_ACTION = '2a3505c93b0035d3f455df82bf976b84';
var USER_AGENT = 'Mozilla/5.0 (Android 13; Mobile; rv:156.0) Gecko/156.0 Firefox/156.0';

function text(node) {
  return node ? String(node.textContent || '').trim() : '';
}
function attr(node, name) {
  return node ? (node.getAttribute(name) || '') : '';
}
function cut(value, max) {
  value = String(value || '').trim();
  return value.length > max ? value.slice(0, max) : value;
}
function absolute(url, base) {
  if (!url) return '';
  if (/^https?:\/\//i.test(url)) return url;
  if (url.slice(0, 2) === '//') return 'https:' + url;
  var origin = /^https?:\/\/[^/]+/i.exec(base);
  if (!origin) return url;
  if (url.charAt(0) === '/') return origin[0] + url;
  var path = base.split('?')[0].split('#')[0];
  return path.slice(0, path.lastIndexOf('/') + 1) + url;
}
function idFromUrl(url) {
  var path = String(url || '').split('?')[0].replace(/\/+$/, '');
  var parts = path.split('/');
  return parts[parts.length - 1] || '';
}
function parseDateYear(value) {
  var m = /(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\s+\d{1,2},?\s+(\d{4})/.exec(value || '');
  return m ? m[1] : null;
}
function getField(root, label) {
  var paragraphs = root.querySelectorAll('p');
  for (var i = 0; i < paragraphs.length; i++) {
    var bold = paragraphs[i].querySelector('b');
    if (text(bold).replace(/:$/, '') === label) {
      return text(paragraphs[i]).replace(text(bold), '').replace(/^\s*:\s*/, '').trim();
    }
  }
  return '';
}
function getGenres(root) {
  var paragraphs = root.querySelectorAll('p');
  for (var i = 0; i < paragraphs.length; i++) {
    var bold = paragraphs[i].querySelector('b');
    if (text(bold).replace(/:$/, '') === 'Genre') {
      return paragraphs[i].querySelectorAll('a').map(function (a) { return text(a); }).filter(Boolean);
    }
  }
  return [];
}
function summaryFromCard(card) {
  var link = card.querySelector('.thumb a');
  if (!link) return null;
  var url = attr(link, 'href');
  var title = text(card.querySelector('h2.jdlflm'));
  var image = card.querySelector('.thumb a .thumbz img');
  if (!title || !url) return null;
  return {
    id: idFromUrl(url),
    title: cut(title, 200),
    description: null,
    coverUrl: absolute(attr(image, 'src'), url)
  };
}
function parseListing(doc) {
  return doc.querySelectorAll('.rapi .venz ul li .detpost')
    .map(summaryFromCard).filter(Boolean);
}
async function fetchDocument(url) {
  var response = await http.get(url, { timeoutMs: 12000, headers: { 'User-Agent': USER_AGENT } });
  if (!response.ok) throw new Error('Otakudesu returned HTTP ' + response.status);
  return HTML.parse(response.text());
}
function pageResult(items, page, selector) {
  // Otakudesu's markup does not expose a reliable last-page marker. An empty
  // page ends pagination; the user can load the next page while results exist.
  return { items: items, hasNext: items.length > 0 && page < 1000 };
}
async function getOngoing(p) {
  var page = Math.max(1, Number(p && p.page) || 1);
  var doc = await fetchDocument(BASE + '/ongoing-anime/page/' + page + '/');
  return pageResult(parseListing(doc), page);
}
async function getCompleted(p) {
  var page = Math.max(1, Number(p && p.page) || 1);
  var doc = await fetchDocument(BASE + '/complete-anime/page/' + page + '/');
  return pageResult(parseListing(doc), page);
}
async function search(p) {
  var query = String(p && p.query || '').trim();
  if (!query) return { items: [], hasNext: false };
  var url = BASE + '/?s=' + encodeURIComponent(query) + '&post_type=anime';
  var doc = await fetchDocument(url);
  var items = doc.querySelectorAll('ul.chivsrc li').map(function (element) {
    var link = element.querySelector('h2 a');
    var image = element.querySelector('img');
    var href = attr(link, 'href');
    var title = text(link);
    if (!href || !title) return null;
    return {
      id: idFromUrl(href),
      title: cut(title, 200),
      description: null,
      coverUrl: absolute(attr(image, 'src'), href)
    };
  }).filter(Boolean);
  // The current scraper also treats search as a single page.
  return { items: items, hasNext: false };
}
async function getDetail(p) {
  var id = String(p && p.id || '').trim();
  if (!id || id.indexOf('/') !== -1 || id.indexOf('..') !== -1) throw new Error('Invalid anime id');
  var url = BASE + '/anime/' + encodeURIComponent(id) + '/';
  var doc = await fetchDocument(url);
  var root = doc.querySelector('.venser');
  if (!root) throw new Error('Anime detail not found: ' + id);

  var title = getField(root, 'Judul') || text(doc.querySelector('h1.posttl')) || id;
  var releaseDate = getField(root, 'Tanggal Rilis');
  var studio = getField(root, 'Studio');
  var status = getField(root, 'Status');
  var type = getField(root, 'Tipe');
  var score = getField(root, 'Skor');
  var synopsisNode = root.querySelector('div.sinopc');
  var synopsis = synopsisNode
    ? synopsisNode.querySelectorAll('p').map(function (p) { return text(p); }).filter(Boolean).join('\n\n')
    : '';
  var poster = attr(root.querySelector('img'), 'src');
  var episodeLists = root.querySelectorAll('.episodelist');
  var episodes = [];
  if (episodeLists.length > 1) {
    episodes = episodeLists[1].querySelectorAll('ul li').map(function (row) {
      var a = row.querySelector('a');
      var href = attr(a, 'href');
      var label = text(a);
      if (!href || !label) return null;
      return { id: idFromUrl(href), title: cut(label, 200) };
    }).filter(Boolean).reverse();
  }

  var genres = getGenres(root);
  var description = synopsis ? cut(synopsis, 4000) : null;
  // The host API v1 intentionally has a compact detail model; extra metadata
  // is folded into description so it remains visible without changing the API.
  var meta = [];
  if (studio) meta.push('Studio: ' + studio);
  if (releaseDate) meta.push('Release: ' + releaseDate);
  if (type) meta.push('Type: ' + type);
  if (score) meta.push('Score: ' + score);
  if (meta.length) description = (description ? description + '\n\n' : '') + meta.join('\n');

  return {
    id: id,
    title: cut(title, 200),
    description: description,
    coverUrl: poster ? absolute(poster, url) : null,
    genres: genres.slice(0, 50),
    status: status ? cut(status, 50) : null,
    episodes: episodes
  };
}
function qualityOf(list) {
  var classes = String(attr(list, 'class')).split(/\s+/);
  var qualities = ['360p', '480p', '720p', '1080p'];
  for (var i = 0; i < qualities.length; i++) {
    if (classes.indexOf('m' + qualities[i]) !== -1) return qualities[i];
  }
  return 'unknown';
}
async function getStreams(p) {
  var id = String(p && p.id || '').trim();
  if (!id || id.indexOf('/') !== -1 || id.indexOf('..') !== -1) throw new Error('Invalid episode id');
  var episodeUrl = BASE + '/episode/' + encodeURIComponent(id) + '/';
  var doc = await fetchDocument(episodeUrl);
  var sources = [];
  doc.querySelectorAll('div.mirrorstream ul').forEach(function (list) {
    var quality = qualityOf(list);
    list.querySelectorAll('li a[data-content]').forEach(function (link, index) {
      var encoded = attr(link, 'data-content').trim();
      if (!encoded) return;
      sources.push({
        id: 'mirror-' + sources.length,
        label: cut(text(link) || 'Server ' + (index + 1), 100) + ' · ' + quality,
        url: null,
        extra: { encoded: encoded, episodeUrl: episodeUrl, quality: quality }
      });
    });
  });
  return sources.slice(0, 50);
}

// Decode base64 UTF-8 without requiring Node.js Buffer or browser atob.
function decodeBase64Utf8(input) {
  var alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  var bytes = [];
  var buffer = 0, bits = 0;
  input = String(input || '').replace(/[^A-Za-z0-9+/=]/g, '');
  for (var i = 0; i < input.length; i++) {
    var ch = input.charAt(i);
    if (ch === '=') break;
    var value = alphabet.indexOf(ch);
    if (value < 0) continue;
    buffer = (buffer << 6) | value;
    bits += 6;
    if (bits >= 8) {
      bits -= 8;
      bytes.push((buffer >> bits) & 255);
    }
  }
  var encoded = '';
  for (var j = 0; j < bytes.length; j++) {
    encoded += '%' + bytes[j].toString(16).padStart(2, '0');
  }
  try { return decodeURIComponent(encoded); }
  catch (_) { throw new Error('Otakudesu returned invalid base64 UTF-8 data'); }
}
function formEncode(object) {
  return Object.keys(object).map(function (key) {
    var value = object[key];
    if (value === undefined || value === null) value = '';
    if (typeof value === 'object') value = JSON.stringify(value);
    return encodeURIComponent(key) + '=' + encodeURIComponent(String(value));
  }).join('&');
}
async function resolveStream(p) {
  var source = p && p.source;
  var extra = source && source.extra;
  if (!extra || typeof extra.encoded !== 'string' || typeof extra.episodeUrl !== 'string') {
    if (source && source.url) return { url: source.url, type: null, headers: {} };
    throw new Error('Stream source is missing its Otakudesu metadata');
  }

  var headers = {
    'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
    'Origin': BASE,
    'Referer': extra.episodeUrl,
    'User-Agent': USER_AGENT,
    'X-Requested-With': 'XMLHttpRequest'
  };
  var nonceResponse = await http.post(AJAX, formEncode({ action: NONCE_ACTION }), {
    timeoutMs: 12000,
    headers: headers
  });
  if (!nonceResponse.ok) throw new Error('Could not fetch stream nonce (HTTP ' + nonceResponse.status + ')');
  var nonceJson;
  try { nonceJson = JSON.parse(nonceResponse.text()); }
  catch (_) { throw new Error('Otakudesu returned an invalid nonce response'); }
  if (!nonceJson || !nonceJson.data) throw new Error('Otakudesu nonce is missing');

  var decoded;
  try { decoded = JSON.parse(decodeBase64Utf8(extra.encoded)); }
  catch (_) { throw new Error('Could not decode the selected stream source'); }
  decoded.action = RESOLVE_ACTION;
  decoded.nonce = nonceJson.data;

  var response = await http.post(AJAX, formEncode(decoded), {
    timeoutMs: 12000,
    headers: headers
  });
  if (!response.ok) throw new Error('Could not resolve stream (HTTP ' + response.status + ')');
  var result;
  try { result = JSON.parse(response.text()); }
  catch (_) { throw new Error('Otakudesu returned an invalid stream response'); }
  if (!result || !result.data) throw new Error('Otakudesu stream response is empty');

  var embedHtml = decodeBase64Utf8(result.data);
  var iframe = HTML.parse(embedHtml).querySelector('iframe');
  var embedUrl = iframe && iframe.getAttribute('src');
  if (!embedUrl) throw new Error('Could not find the resolved video iframe');
  embedUrl = absolute(embedUrl, extra.episodeUrl);
  // Port of kyounime_scraper's VidhideExtractor. It resolves the known
  // Vidhide-family embeds to their HLS playlist when their page exposes one.
  if (/vidhide|vidi|streamhide|earnvids/i.test(embedUrl)) {
    var playerResponse = await http.get(embedUrl, {
      timeoutMs: 15000,
      headers: {
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        'Referer': extra.episodeUrl
      }
    });
    if (!playerResponse.ok) throw new Error('Video host returned HTTP ' + playerResponse.status);
    var playerDoc = HTML.parse(playerResponse.text());
    var streamUrl = findHlsInDocument(playerDoc);
    if (!streamUrl) {
      var scripts = playerDoc.querySelectorAll('script');
      for (var i = 0; i < scripts.length && !streamUrl; i++) {
        var packed = unpackPackedScript(text(scripts[i]));
        if (packed) streamUrl = findHlsInText(packed);
      }
    }
    if (!streamUrl) throw new Error('Could not find an HLS playlist in the video host page');
    streamUrl = absolute(streamUrl, embedUrl);
    return {
      url: streamUrl,
      type: 'hls',
      headers: {
        Referer: embedUrl,
        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
        Origin: originOf(embedUrl)
      }
    };
  }

  // Other mirrors are returned as embed URLs; playback depends on the host
  // player supporting iframe/embed URLs.
  return {
    url: embedUrl,
    type: 'embed',
    headers: { Referer: extra.episodeUrl }
  };
}
function originOf(url) {
  var m = /^(https?:\/\/[^/]+)/i.exec(url);
  return m ? m[1] : '';
}
function findHlsInDocument(doc) {
  var scripts = doc.querySelectorAll('script');
  for (var i = 0; i < scripts.length; i++) {
    var found = findHlsInText(text(scripts[i]));
    if (found) return found;
  }
  return null;
}
function findHlsInText(source) {
  var names = ['hls4', 'hls3', 'hls2'];
  for (var i = 0; i < names.length; i++) {
    var pattern = new RegExp("[\\\"']?" + names[i] + "[\\\"']?\\\\s*:\\\\s*[\\\"']([^\\\"']+)[\\\"']");
    var match = pattern.exec(source);
    if (match) return match[1];
  }
  var fileMatch = /file\s*:\s*['"]([^'"]+\.m3u8[^'"]*)['"]/.exec(source);
  return fileMatch ? fileMatch[1] : null;
}
function unpackPackedScript(source) {
  var match = /}\s*\('(.*)',\s*(\d+),\s*(\d+),\s*'(.*)'\.split/.exec(source.trim());
  if (!match) return null;
  var payload = match[1];
  var radix = Number(match[2]);
  var count = Number(match[3]);
  var words = match[4].split('|');
  if (!radix || count > 20000 || words.length > 20000) return null;
  function baseN(value, base) { return value.toString(base); }
  var dictionary = {};
  var index = count;
  while (index-- > 0) {
    var key = baseN(index, radix);
    dictionary[key] = words[index] || key;
  }
  return payload.replace(/\b\w+\b/g, function (word) {
    return Object.prototype.hasOwnProperty.call(dictionary, word) ? dictionary[word] : word;
  });
}

module.exports = {
  getOngoing: getOngoing,
  getCompleted: getCompleted,
  search: search,
  getDetail: getDetail,
  getStreams: getStreams,
  resolveStream: resolveStream
};
