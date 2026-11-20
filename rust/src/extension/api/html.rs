//! HTML parsing bindings for extension scripts.
//!
//! JavaScript API (all properties are read-only):
//!
//! ```js
//! const doc = new Document(response.text);   // throws if a size limit is hit
//!
//! doc.select("div.card > a[href]");          // Element[]
//! doc.selectFirst("h1");                     // Element | undefined
//! doc.text;                                  // all text, in source order
//!
//! el.tag; el.id; el.className; el.classList; // "a", "x", "a b", ["a", "b"]
//! el.text; el.normalizedText;                // raw text / whitespace-collapsed
//! el.attr("href");                           // string | undefined
//! el.hasAttr("disabled"); el.hasClass("on"); el.attrs;
//! el.parent; el.children;                    // Element | undefined / Element[]
//! el.nextSibling; el.previousSibling;        // element siblings only
//! el.select(css); el.selectFirst(css);       // descendants only
//! el.matches(css); el.closest(css);
//! ```
//!
//! `astral-html` does not expose source spans, so there is no `innerHTML` or
//! `outerHTML`; scrapers should read `text` and attributes instead.

use std::ops::Range;
use std::sync::Arc;

use astral_html::{Document as Parsed, Element as Node, Limits};
use rquickjs::{Class, Ctx, Exception, JsLifetime, Object, class::Trace};

use crate::extension::api::selector::Selector;

const MAX_HTML_BYTES: usize = 4 * 1024 * 1024;
const MAX_NODES: usize = 200_000;
const MAX_DEPTH: usize = 256;

/// An owned, indexed view of a parsed document.
///
/// Elements are numbered in source order (a pre-order walk), so the
/// descendants of element `i` are exactly the indices `i + 1..end[i]`.
pub struct Tree {
    // Drop order matters: `nodes` borrows from `_doc`, which borrows from
    // `_source`. Fields are dropped in declaration order, so keep it this way.
    nodes: Vec<Node<'static, 'static>>,
    _doc: Arc<Parsed<'static>>,
    _source: Arc<str>,

    parent: Vec<Option<usize>>,
    end: Vec<usize>,
    children: Vec<Vec<usize>>,
    roots: Vec<usize>,
    /// Position of each element within its sibling list.
    position: Vec<usize>,
}

impl Tree {
    pub fn parse(source: String) -> Result<Self, astral_html::Error> {
        let limits = Limits {
            max_input_bytes: MAX_HTML_BYTES,
            max_nodes: MAX_NODES,
            max_depth: MAX_DEPTH,
        };

        // The source and the document live in `Arc`s so that moving `Tree`
        // around never moves the data the borrows below point into. (A `Box`
        // would also work in practice, but moving a `Box` is formally an
        // aliasing violation for the references derived from it.)
        let source: Arc<str> = Arc::from(source);

        // SAFETY: `source` is stored in the returned `Tree`, is never mutated,
        // and outlives every borrow made from it, because `nodes` and `_doc`
        // are dropped before `_source` (see the field order above). The
        // extended lifetime never escapes: `Tree` hands out only owned data.
        let source_ref: &'static str = unsafe { &*Arc::as_ptr(&source) };

        let doc = Arc::new(Parsed::parse_with_limits(source_ref, limits)?);

        // SAFETY: same argument as above, for `_doc` and `nodes`.
        let doc_ref: &'static Parsed<'static> = unsafe { &*Arc::as_ptr(&doc) };

        let nodes: Vec<Node<'static, 'static>> = doc_ref.elements().collect();
        let count = nodes.len();

        let mut parent = vec![None; count];
        let mut end = vec![count; count];
        let mut children = vec![Vec::new(); count];
        let mut roots = Vec::new();
        let mut position = vec![0; count];

        // Elements arrive in pre-order, so a stack indexed by depth recovers
        // both the parent and the end of each subtree in one pass.
        let mut stack: Vec<usize> = Vec::new();

        for (index, node) in nodes.iter().enumerate() {
            let mut depth = 0;
            let mut ancestor = node.parent();

            while let Some(element) = ancestor {
                depth += 1;
                ancestor = element.parent();
            }

            while stack.len() > depth {
                if let Some(finished) = stack.pop() {
                    end[finished] = index;
                }
            }

            parent[index] = stack.last().copied();

            let siblings = match parent[index] {
                Some(parent) => &mut children[parent],
                None => &mut roots,
            };

            position[index] = siblings.len();
            siblings.push(index);
            stack.push(index);
        }

        Ok(Self {
            nodes,
            _doc: doc,
            _source: source,
            parent,
            end,
            children,
            roots,
            position,
        })
    }

    pub fn len(&self) -> usize {
        self.nodes.len()
    }

    pub fn is_empty(&self) -> bool {
        self.nodes.is_empty()
    }

    pub fn name(&self, index: usize) -> &str {
        self.nodes[index].name()
    }

    pub fn attribute(&self, index: usize, name: &str) -> Option<&str> {
        self.nodes[index]
            .attribute(name)
            .map(|attribute| attribute.value())
    }

    pub fn attributes(&self, index: usize) -> Vec<(&str, &str)> {
        self.nodes[index]
            .attributes()
            .map(|attribute| (&*attribute.name, attribute.value()))
            .collect()
    }

    pub fn has_attribute(&self, index: usize, name: &str) -> bool {
        self.nodes[index].has_attribute(name)
    }

    pub fn text(&self, index: usize) -> String {
        self.nodes[index].text().into_owned()
    }

    pub fn parent(&self, index: usize) -> Option<usize> {
        self.parent[index]
    }

    pub fn children(&self, index: usize) -> &[usize] {
        &self.children[index]
    }

    /// The element's siblings, itself included, in source order.
    pub fn siblings(&self, index: usize) -> &[usize] {
        match self.parent[index] {
            Some(parent) => &self.children[parent],
            None => &self.roots,
        }
    }

    pub fn previous_sibling(&self, index: usize) -> Option<usize> {
        let position = self.position[index];

        position
            .checked_sub(1)
            .map(|previous| self.siblings(index)[previous])
    }

    pub fn next_sibling(&self, index: usize) -> Option<usize> {
        self.siblings(index).get(self.position[index] + 1).copied()
    }

    /// Indices of the descendants of `index`, excluding itself.
    pub fn descendants(&self, index: usize) -> Range<usize> {
        index + 1..self.end[index]
    }

    pub fn all(&self) -> Range<usize> {
        0..self.nodes.len()
    }

    pub fn root_text(&self) -> String {
        self.roots
            .iter()
            .map(|root| self.nodes[*root].text())
            .collect::<Vec<_>>()
            .concat()
    }

    /// Elements in `scope` matching `selector`, in source order.
    ///
    /// Selectors are matched against the whole document, so a scoped query
    /// like `el.select("section a")` may use ancestors outside the scope,
    /// just like `querySelectorAll` in a browser.
    pub fn select(&self, selector: &Selector, scope: Range<usize>) -> Vec<usize> {
        scope
            .filter(|index| selector.matches(self, *index))
            .collect()
    }
}

fn js_error(ctx: &Ctx<'_>, message: impl AsRef<str>) -> rquickjs::Error {
    Exception::throw_message(ctx, message.as_ref())
}

fn parse_selector(ctx: &Ctx<'_>, css: &str) -> rquickjs::Result<Selector> {
    Selector::parse(css).map_err(|message| js_error(ctx, message))
}

#[derive(Clone, Trace, JsLifetime)]
#[rquickjs::class(rename = "Document")]
pub struct Document {
    #[qjs(skip_trace)]
    tree: Arc<Tree>,
}

#[derive(Clone, Trace, JsLifetime)]
#[rquickjs::class(rename = "Element")]
pub struct Element {
    #[qjs(skip_trace)]
    tree: Arc<Tree>,

    #[qjs(skip_trace)]
    index: usize,
}

impl Document {
    fn wrap_all<'js>(
        &self,
        ctx: &Ctx<'js>,
        indices: Vec<usize>,
    ) -> rquickjs::Result<Vec<Class<'js, Element>>> {
        indices
            .into_iter()
            .map(|index| Element::wrap(ctx, &self.tree, index))
            .collect()
    }
}

impl Element {
    fn wrap<'js>(
        ctx: &Ctx<'js>,
        tree: &Arc<Tree>,
        index: usize,
    ) -> rquickjs::Result<Class<'js, Element>> {
        Class::instance(
            ctx.clone(),
            Element {
                tree: Arc::clone(tree),
                index,
            },
        )
    }

    fn wrap_all<'js>(
        &self,
        ctx: &Ctx<'js>,
        indices: Vec<usize>,
    ) -> rquickjs::Result<Vec<Class<'js, Element>>> {
        indices
            .into_iter()
            .map(|index| Self::wrap(ctx, &self.tree, index))
            .collect()
    }
}

#[rquickjs::methods]
impl Document {
    #[qjs(constructor)]
    pub fn new<'js>(ctx: Ctx<'js>, html: String) -> rquickjs::Result<Self> {
        let tree = Tree::parse(html).map_err(|e| js_error(&ctx, e.to_string()))?;

        Ok(Self {
            tree: Arc::new(tree),
        })
    }

    #[qjs(get)]
    pub fn text(&self) -> String {
        self.tree.root_text()
    }

    #[qjs(rename = "select")]
    pub fn select<'js>(
        &self,
        ctx: Ctx<'js>,
        css: String,
    ) -> rquickjs::Result<Vec<Class<'js, Element>>> {
        let selector = parse_selector(&ctx, &css)?;
        let indices = self.tree.select(&selector, self.tree.all());

        self.wrap_all(&ctx, indices)
    }

    #[qjs(rename = "selectFirst")]
    pub fn select_first<'js>(
        &self,
        ctx: Ctx<'js>,
        css: String,
    ) -> rquickjs::Result<Option<Class<'js, Element>>> {
        let selector = parse_selector(&ctx, &css)?;

        self.tree
            .all()
            .find(|index| selector.matches(&self.tree, *index))
            .map(|index| Element::wrap(&ctx, &self.tree, index))
            .transpose()
    }
}

#[rquickjs::methods]
impl Element {
    #[qjs(get, rename = "tag")]
    pub fn tag(&self) -> String {
        self.tree.name(self.index).to_owned()
    }

    #[qjs(get, rename = "id")]
    pub fn id(&self) -> String {
        self.tree
            .attribute(self.index, "id")
            .unwrap_or_default()
            .to_owned()
    }

    #[qjs(get, rename = "className")]
    pub fn class_name(&self) -> String {
        self.tree
            .attribute(self.index, "class")
            .unwrap_or_default()
            .to_owned()
    }

    #[qjs(get, rename = "classList")]
    pub fn class_list(&self) -> Vec<String> {
        self.tree
            .attribute(self.index, "class")
            .unwrap_or_default()
            .split_ascii_whitespace()
            .map(str::to_owned)
            .collect()
    }

    #[qjs(get, rename = "text")]
    pub fn text(&self) -> String {
        self.tree.text(self.index)
    }

    #[qjs(get, rename = "normalizedText")]
    pub fn normalized_text(&self) -> String {
        self.tree
            .text(self.index)
            .split_whitespace()
            .collect::<Vec<_>>()
            .join(" ")
    }

    #[qjs(get, rename = "attrs")]
    pub fn attrs<'js>(&self, ctx: Ctx<'js>) -> rquickjs::Result<Object<'js>> {
        let object = Object::new(ctx)?;

        for (name, value) in self.tree.attributes(self.index) {
            object.set(name, value)?;
        }

        Ok(object)
    }

    #[qjs(rename = "attr")]
    pub fn attr(&self, name: String) -> Option<String> {
        self.tree.attribute(self.index, &name).map(str::to_owned)
    }

    #[qjs(rename = "hasAttr")]
    pub fn has_attr(&self, name: String) -> bool {
        self.tree.has_attribute(self.index, &name)
    }

    #[qjs(rename = "hasClass")]
    pub fn has_class(&self, class: String) -> bool {
        self.tree
            .attribute(self.index, "class")
            .is_some_and(|value| value.split_ascii_whitespace().any(|c| c == class))
    }

    #[qjs(get, rename = "parent")]
    pub fn parent<'js>(&self, ctx: Ctx<'js>) -> rquickjs::Result<Option<Class<'js, Element>>> {
        self.tree
            .parent(self.index)
            .map(|index| Self::wrap(&ctx, &self.tree, index))
            .transpose()
    }

    #[qjs(get, rename = "children")]
    pub fn children<'js>(&self, ctx: Ctx<'js>) -> rquickjs::Result<Vec<Class<'js, Element>>> {
        self.wrap_all(&ctx, self.tree.children(self.index).to_vec())
    }

    #[qjs(get, rename = "nextSibling")]
    pub fn next_sibling<'js>(
        &self,
        ctx: Ctx<'js>,
    ) -> rquickjs::Result<Option<Class<'js, Element>>> {
        self.tree
            .next_sibling(self.index)
            .map(|index| Self::wrap(&ctx, &self.tree, index))
            .transpose()
    }

    #[qjs(get, rename = "previousSibling")]
    pub fn previous_sibling<'js>(
        &self,
        ctx: Ctx<'js>,
    ) -> rquickjs::Result<Option<Class<'js, Element>>> {
        self.tree
            .previous_sibling(self.index)
            .map(|index| Self::wrap(&ctx, &self.tree, index))
            .transpose()
    }

    #[qjs(rename = "select")]
    pub fn select<'js>(
        &self,
        ctx: Ctx<'js>,
        css: String,
    ) -> rquickjs::Result<Vec<Class<'js, Element>>> {
        let selector = parse_selector(&ctx, &css)?;
        let indices = self
            .tree
            .select(&selector, self.tree.descendants(self.index));

        self.wrap_all(&ctx, indices)
    }

    #[qjs(rename = "selectFirst")]
    pub fn select_first<'js>(
        &self,
        ctx: Ctx<'js>,
        css: String,
    ) -> rquickjs::Result<Option<Class<'js, Element>>> {
        let selector = parse_selector(&ctx, &css)?;

        self.tree
            .descendants(self.index)
            .find(|index| selector.matches(&self.tree, *index))
            .map(|index| Self::wrap(&ctx, &self.tree, index))
            .transpose()
    }

    #[qjs(rename = "matches")]
    pub fn matches<'js>(&self, ctx: Ctx<'js>, css: String) -> rquickjs::Result<bool> {
        Ok(parse_selector(&ctx, &css)?.matches(&self.tree, self.index))
    }

    /// The nearest ancestor-or-self matching `css`.
    #[qjs(rename = "closest")]
    pub fn closest<'js>(
        &self,
        ctx: Ctx<'js>,
        css: String,
    ) -> rquickjs::Result<Option<Class<'js, Element>>> {
        let selector = parse_selector(&ctx, &css)?;
        let mut current = Some(self.index);

        while let Some(index) = current {
            if selector.matches(&self.tree, index) {
                return Ok(Some(Self::wrap(&ctx, &self.tree, index)?));
            }

            current = self.tree.parent(index);
        }

        Ok(None)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const PAGE: &str = r#"
        <html><body>
          <ul id="list" class="items big">
            <li class="item first"><a href="/a" rel="nofollow">A &amp; B</a></li>
            <li class="item"><a href="/b" data-x="1">B</a><span>s1</span></li>
            <li class="item last"><a href="https://x.test/c">C</a></li>
          </ul>
          <p>one</p><p class="note">two</p><div>three</div><p>four</p>
        </body></html>
    "#;

    fn select(tree: &Tree, css: &str) -> Vec<String> {
        let selector = Selector::parse(css).unwrap();

        tree.select(&selector, tree.all())
            .into_iter()
            .map(|i| {
                let id = tree.attribute(i, "id").map(|v| format!("#{v}"));
                format!("{}{}", tree.name(i), id.unwrap_or_default())
            })
            .collect()
    }

    fn texts(tree: &Tree, css: &str) -> Vec<String> {
        let selector = Selector::parse(css).unwrap();

        tree.select(&selector, tree.all())
            .into_iter()
            .map(|i| tree.text(i))
            .collect()
    }

    #[test]
    fn indexes_the_tree() {
        let tree = Tree::parse(PAGE.into()).unwrap();

        assert!(!tree.is_empty());

        let ul = tree.all().find(|i| tree.name(*i) == "ul").unwrap();

        assert_eq!(tree.children(ul).len(), 3);
        assert_eq!(tree.parent(tree.children(ul)[0]), Some(ul));
        assert_eq!(tree.parent(0), None);
        assert!(tree.descendants(ul).all(|i| tree.parent(i).is_some()));
        assert_eq!(
            tree.next_sibling(tree.children(ul)[0]),
            Some(tree.children(ul)[1])
        );
        assert_eq!(tree.previous_sibling(tree.children(ul)[0]), None);
        assert_eq!(tree.len(), tree.all().len());
    }

    #[test]
    fn basic_selectors() {
        let tree = Tree::parse(PAGE.into()).unwrap();

        assert_eq!(select(&tree, "ul"), ["ul#list"]);
        assert_eq!(select(&tree, "#list"), ["ul#list"]);
        assert_eq!(select(&tree, ".items.big"), ["ul#list"]);
        assert_eq!(select(&tree, "li").len(), 3);
        assert_eq!(select(&tree, "ul li a").len(), 3);
        assert_eq!(select(&tree, "ul > a").len(), 0);
        assert_eq!(select(&tree, "li > a").len(), 3);
        assert_eq!(select(&tree, "UL").len(), 1);
        assert_eq!(select(&tree, "li, p").len(), 6);
    }

    #[test]
    fn attribute_selectors() {
        let tree = Tree::parse(PAGE.into()).unwrap();

        assert_eq!(select(&tree, "a[href]").len(), 3);
        assert_eq!(select(&tree, "a[data-x]").len(), 1);
        assert_eq!(select(&tree, "a[href='/b']").len(), 1);
        assert_eq!(select(&tree, "a[href^='/']").len(), 2);
        assert_eq!(select(&tree, "a[href$=c]").len(), 1);
        assert_eq!(select(&tree, "a[href*='x.test']").len(), 1);
        assert_eq!(select(&tree, "a[rel~=nofollow]").len(), 1);
        assert_eq!(select(&tree, "a[REL=NOFOLLOW i]").len(), 1);
        assert_eq!(select(&tree, "a[href^='']").len(), 0);
    }

    #[test]
    fn structural_selectors() {
        let tree = Tree::parse(PAGE.into()).unwrap();

        assert_eq!(texts(&tree, "li:first-child"), ["A & B"]);
        assert_eq!(texts(&tree, "li:last-child"), ["C"]);
        assert_eq!(texts(&tree, "li:nth-child(2)"), ["Bs1"]);
        assert_eq!(texts(&tree, "li:nth-child(odd)"), ["A & B", "C"]);
        assert_eq!(texts(&tree, "li:nth-last-child(1)"), ["C"]);
        assert_eq!(texts(&tree, "li:not(.first):not(.last)"), ["Bs1"]);
        assert_eq!(texts(&tree, "p:first-of-type"), ["one"]);
        assert_eq!(texts(&tree, "p:last-of-type"), ["four"]);
        assert_eq!(texts(&tree, "p:nth-of-type(2)"), ["two"]);
        assert_eq!(select(&tree, "html:root"), ["html"]);
        assert_eq!(select(&tree, "li:not(li)").len(), 0);
    }

    #[test]
    fn sibling_combinators() {
        let tree = Tree::parse(PAGE.into()).unwrap();

        assert_eq!(texts(&tree, "p + p"), ["two"]);
        assert_eq!(texts(&tree, "p.note + div"), ["three"]);
        assert_eq!(texts(&tree, "p ~ p"), ["two", "four"]);
        assert_eq!(texts(&tree, "ul ~ div"), ["three"]);
    }

    #[test]
    fn text_decodes_entities() {
        let tree = Tree::parse(PAGE.into()).unwrap();

        assert_eq!(texts(&tree, "li.first a"), ["A & B"]);
    }

    #[test]
    fn limits_are_enforced() {
        let deep = "<div>".repeat(MAX_DEPTH + 10);

        assert!(Tree::parse(deep).is_err());
        assert!(Tree::parse("x".repeat(MAX_HTML_BYTES + 1)).is_err());
    }

    #[test]
    fn tolerates_garbage() {
        for html in [
            "",
            "plain text",
            "<<<>>>",
            "</div></div>",
            "<a href=",
            "<p><b>x</p>",
        ] {
            Tree::parse(html.into()).unwrap();
        }
    }

    mod js {
        use crate::extension::runtime::JavascriptRuntime;

        async fn run(body: &str) {
            let runtime = JavascriptRuntime::new().await.unwrap();

            let script = format!(
                r#"(async () => {{
                    const assert = (cond, msg) => {{
                        if (!cond) throw new Error("assertion failed: " + msg);
                    }};
                    const eq = (a, b, msg) => assert(
                        JSON.stringify(a) === JSON.stringify(b),
                        msg + " (got " + JSON.stringify(a) + ")"
                    );
                    {body}
                }})()"#
            );

            if let Err(error) = runtime.run_script(&script).await {
                let message = runtime
                    .context
                    .async_with(async |ctx| {
                        rquickjs::CaughtError::from_error(&ctx, error).to_string()
                    })
                    .await;

                panic!("script failed: {message}");
            }
        }

        const HTML: &str = r#"
            <div class="card"><a class="t" href="/anime/1"> One  <b>Piece</b> </a>
              <img src="/1.jpg" alt=""></div>
            <div class="card"><a class="t" href="/anime/2">Two</a></div>
        "#;

        #[tokio::test]
        async fn document_and_element_api() {
            run(&format!(
                r#"
                const doc = new Document(`{HTML}`);
                const cards = doc.select("div.card");
                eq(cards.length, 2, "card count");

                const link = cards[0].selectFirst("a.t");
                eq(link.tag, "a", "tag");
                eq(link.attr("href"), "/anime/1", "attr");
                eq(link.attr("missing"), undefined, "missing attr");
                eq(link.hasAttr("href"), true, "hasAttr");
                eq(link.hasClass("t"), true, "hasClass");
                eq(link.classList, ["t"], "classList");
                eq(link.className, "t", "className");
                eq(link.text, " One  Piece ", "text");
                eq(link.normalizedText, "One Piece", "normalizedText");
                eq(link.attrs, {{ class: "t", href: "/anime/1" }}, "attrs");
                eq(link.parent.hasClass("card"), true, "parent");
                eq(link.nextSibling.tag, "img", "nextSibling");
                eq(link.previousSibling, undefined, "previousSibling");
                eq(cards[0].children.length, 2, "children");
                eq(link.closest(".card").className, "card", "closest");
                eq(link.closest("section"), undefined, "closest miss");
                eq(link.matches("div a"), true, "matches");
                eq(cards[1].select("a").length, 1, "scoped select");
                eq(doc.select("a").map(a => a.attr("href")),
                   ["/anime/1", "/anime/2"], "map");
                eq(doc.selectFirst("nothing"), undefined, "selectFirst miss");
                eq(doc.selectFirst("img").attr("alt"), "", "empty attr");
                assert(doc.text.includes("Two"), "doc.text");
                "#
            ))
            .await;
        }

        #[tokio::test]
        async fn invalid_input_throws() {
            run(r#"
                const doc = new Document("<p>x</p>");
                let message = "";
                try { doc.select("p >"); } catch (e) { message = String(e.message); }
                assert(message.startsWith("Invalid selector"), "bad selector: " + message);

                let threw = false;
                try { new Document("<div>".repeat(1000)); } catch (e) { threw = true; }
                assert(threw, "depth limit");
                "#)
            .await;
        }

        #[tokio::test]
        async fn elements_outlive_the_document_variable() {
            run(r#"
                function grab() {
                    const doc = new Document("<ul><li>a</li><li>b</li></ul>");
                    return doc.select("li");
                }
                const items = grab();
                eq(items.map(i => i.text), ["a", "b"], "kept alive");
                eq(items[0].parent.tag, "ul", "parent kept alive");
                "#)
            .await;
        }
    }
}
