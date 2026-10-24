// Example source for https://books.toscrape.com (a site made for scraping
// practice). It declares three capabilities in manifest.json and exports one
// function for each:
//
//   trending -> getTrending({ page })        => { items, hasNext }
//   search   -> search({ query, page })      => { items, hasNext }
//   detail   -> getDetail({ id })            => { id, title, ... }
//
// Add "ongoing" / "completed" / "catalog" to the manifest and export
// getOngoing / getCompleted / getCatalog to make the app show more tabs.
// Add "streams" (+ "resolve") and getStreams / resolveStream to make episodes
// playable. Nothing else in the app needs to change.

var BASE = 'https://books.toscrape.com/catalogue/';

function cut(text, max) {
  return text && text.length > max ? text.slice(0, max) : text;
}

// Plain ES has no URL class here, so resolve relative links by hand.
// `dir` is a directory URL such as https://host/catalogue/x/
function resolve(dir, ref) {
  if (/^https?:\/\//.test(ref)) return ref;
  var m = /^(https?:\/\/[^\/]+)(\/.*)$/.exec(dir);
  var stack = m[2].split('/').filter(Boolean);
  ref.split('/').forEach(function (seg) {
    if (seg === '..') stack.pop();
    else if (seg !== '.' && seg !== '') stack.push(seg);
  });
  return m[1] + '/' + stack.join('/');
}

async function fetchPage(page) {
  var res = await http.get(BASE + 'page-' + page + '.html', { timeoutMs: 10000 });
  if (res.status === 404) return null; // past the last page
  if (!res.ok) throw new Error('Site answered HTTP ' + res.status);
  return HTML.parse(res.text());
}

function parseList(doc, query) {
  var items = [];
  doc.querySelectorAll('article.product_pod').forEach(function (card) {
    var link = card.querySelector('h3 a');
    if (!link) return; // skip cards that don't look as expected
    var title = link.getAttribute('title') || link.textContent.trim();
    if (query && title.toLowerCase().indexOf(query.toLowerCase()) === -1) return;

    var img = card.querySelector('img.thumbnail');
    var price = card.querySelector('p.price_color');
    items.push({
      // ids are short and stable: "a-light-in-the-attic_1000"
      id: link.getAttribute('href').split('/')[0].slice(0, 128),
      title: cut(title, 200),
      description: price ? price.textContent.trim() : null,
      coverUrl: img ? resolve(BASE, img.getAttribute('src')) : null,
    });
  });
  return { items: items, hasNext: doc.querySelector('li.next') !== null };
}

// capability: trending (this site has no trending list; its paged catalogue
// stands in so the example shows pagination)
async function getTrending(p) {
  var doc = await fetchPage(p.page);
  if (!doc) return { items: [], hasNext: false };
  return parseList(doc, null);
}

// capability: search (the site has no search either, so this filters one page
// of the catalogue per call; "Load more" in the app fetches the next page)
async function search(p) {
  var doc = await fetchPage(p.page);
  if (!doc) return { items: [], hasNext: false };
  return parseList(doc, p.query);
}

// capability: detail
async function getDetail(p) {
  var dir = BASE + p.id + '/';
  var res = await http.get(dir + 'index.html', { timeoutMs: 10000 });
  if (!res.ok) throw new Error('Book not found (HTTP ' + res.status + ')');

  var doc = HTML.parse(res.text());
  var title = doc.querySelector('div.product_main h1');
  var desc = doc.querySelector('article.product_page > p');
  var img = doc.querySelector('#product_gallery img');
  var crumbs = doc.querySelectorAll('ul.breadcrumb li'); // Home / Books / Genre / Title
  var stock = doc.querySelector('p.availability');

  return {
    id: p.id,
    title: cut(title ? title.textContent.trim() : p.id, 200),
    description: desc ? cut(desc.textContent.trim(), 2000) : null,
    coverUrl: img ? resolve(dir, img.getAttribute('src')) : null,
    genres: crumbs.length > 2 ? [crumbs[2].textContent.trim()] : [],
    status: stock ? stock.textContent.trim() : null,
    episodes: [], // books have none; an anime plugin lists { id, title } here
  };
}

module.exports = { getTrending: getTrending, search: search, getDetail: getDetail };
