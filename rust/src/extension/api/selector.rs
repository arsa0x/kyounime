//! A small CSS selector engine over [`Tree`].
//!
//! Supported syntax:
//!
//! * type and universal selectors: `a`, `*`
//! * `#id`, `.class`
//! * attributes: `[a]`, `[a=v]`, `[a~=v]`, `[a|=v]`, `[a^=v]`, `[a$=v]`,
//!   `[a*=v]`, with an optional ` i` flag for case-insensitive matching
//! * combinators: descendant (` `), child (`>`), adjacent (`+`), sibling (`~`)
//! * selector lists: `a, b`
//! * pseudo-classes: `:first-child`, `:last-child`, `:only-child`,
//!   `:first-of-type`, `:last-of-type`, `:only-of-type`, `:nth-child()`,
//!   `:nth-last-child()`, `:nth-of-type()`, `:nth-last-of-type()`, `:root`,
//!   and `:not()` with a (comma separated) list of compound selectors
//!
//! Not supported: backslash escapes, namespaces, pseudo-elements and
//! `:has()`/`:is()`/`:where()`.

use crate::extension::api::html::*;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Combinator {
    Descendant,
    Child,
    Adjacent,
    Sibling,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum AttrOp {
    Exists,
    Equals,
    Includes,
    DashMatch,
    Prefix,
    Suffix,
    Substring,
}

#[derive(Debug, Clone)]
enum Condition {
    Id(String),
    Class(String),
    Attr {
        name: String,
        op: AttrOp,
        value: String,
        ignore_case: bool,
    },
    /// Matches when `a*n + b` (for some `n >= 0`) equals the 1-based position.
    Nth {
        a: i32,
        b: i32,
        from_end: bool,
        of_type: bool,
    },
    Root,
    Not(Vec<Compound>),
}

#[derive(Debug, Clone, Default)]
struct Compound {
    tag: Option<String>,
    conditions: Vec<Condition>,
}

#[derive(Debug, Clone)]
struct Complex {
    compounds: Vec<Compound>,
    /// `combinators[i]` sits between `compounds[i]` and `compounds[i + 1]`.
    combinators: Vec<Combinator>,
}

#[derive(Debug, Clone)]
pub struct Selector {
    alternatives: Vec<Complex>,
}

impl Selector {
    pub fn parse(source: &str) -> Result<Self, String> {
        let mut parser = Parser {
            chars: source.chars().collect(),
            pos: 0,
            depth: 0,
        };

        let mut alternatives = vec![parser.parse_complex()?];

        while parser.eat(',') {
            alternatives.push(parser.parse_complex()?);
        }

        parser.skip_whitespace();

        if parser.pos < parser.chars.len() {
            return Err(parser.error("unexpected character"));
        }

        Ok(Self { alternatives })
    }

    pub fn matches(&self, tree: &Tree, index: usize) -> bool {
        self.alternatives
            .iter()
            .any(|complex| matches_complex(tree, complex, index, complex.compounds.len() - 1))
    }
}

fn matches_complex(tree: &Tree, complex: &Complex, index: usize, k: usize) -> bool {
    if !matches_compound(tree, &complex.compounds[k], index) {
        return false;
    }

    if k == 0 {
        return true;
    }

    match complex.combinators[k - 1] {
        Combinator::Child => tree
            .parent(index)
            .is_some_and(|parent| matches_complex(tree, complex, parent, k - 1)),
        Combinator::Descendant => {
            let mut ancestor = tree.parent(index);

            while let Some(candidate) = ancestor {
                if matches_complex(tree, complex, candidate, k - 1) {
                    return true;
                }

                ancestor = tree.parent(candidate);
            }

            false
        }
        Combinator::Adjacent => tree
            .previous_sibling(index)
            .is_some_and(|sibling| matches_complex(tree, complex, sibling, k - 1)),
        Combinator::Sibling => {
            let mut sibling = tree.previous_sibling(index);

            while let Some(candidate) = sibling {
                if matches_complex(tree, complex, candidate, k - 1) {
                    return true;
                }

                sibling = tree.previous_sibling(candidate);
            }

            false
        }
    }
}

fn matches_compound(tree: &Tree, compound: &Compound, index: usize) -> bool {
    if let Some(tag) = &compound.tag
        && tree.name(index) != tag
    {
        return false;
    }

    compound
        .conditions
        .iter()
        .all(|condition| matches_condition(tree, condition, index))
}

fn matches_condition(tree: &Tree, condition: &Condition, index: usize) -> bool {
    match condition {
        Condition::Id(id) => tree.attribute(index, "id") == Some(id.as_str()),
        Condition::Class(class) => tree
            .attribute(index, "class")
            .is_some_and(|value| value.split_ascii_whitespace().any(|c| c == class)),
        Condition::Attr {
            name,
            op,
            value,
            ignore_case,
        } => tree
            .attribute(index, name)
            .is_some_and(|actual| matches_attribute(actual, *op, value, *ignore_case)),
        Condition::Nth {
            a,
            b,
            from_end,
            of_type,
        } => {
            let siblings = tree.siblings(index);
            let name = tree.name(index);

            let same = |candidate: &&usize| !*of_type || tree.name(**candidate) == name;

            let position = if *from_end {
                siblings
                    .iter()
                    .rev()
                    .filter(same)
                    .position(|candidate| *candidate == index)
            } else {
                siblings
                    .iter()
                    .filter(same)
                    .position(|candidate| *candidate == index)
            };

            match position {
                Some(position) => nth_matches(*a, *b, position as i64 + 1),
                None => false,
            }
        }
        Condition::Root => tree.parent(index).is_none(),
        Condition::Not(compounds) => !compounds
            .iter()
            .any(|compound| matches_compound(tree, compound, index)),
    }
}

fn matches_attribute(actual: &str, op: AttrOp, expected: &str, ignore_case: bool) -> bool {
    if op == AttrOp::Exists {
        return true;
    }

    let (actual, expected) = if ignore_case {
        (actual.to_lowercase(), expected.to_lowercase())
    } else {
        (actual.to_owned(), expected.to_owned())
    };

    match op {
        AttrOp::Exists => true,
        AttrOp::Equals => actual == expected,
        AttrOp::Includes => actual.split_ascii_whitespace().any(|part| part == expected),
        AttrOp::DashMatch => {
            actual == expected
                || actual
                    .strip_prefix(expected.as_str())
                    .is_some_and(|rest| rest.starts_with('-'))
        }
        // Per the spec, an empty value never matches these three operators.
        AttrOp::Prefix => !expected.is_empty() && actual.starts_with(&expected),
        AttrOp::Suffix => !expected.is_empty() && actual.ends_with(&expected),
        AttrOp::Substring => !expected.is_empty() && actual.contains(&expected),
    }
}

fn nth_matches(a: i32, b: i32, position: i64) -> bool {
    let (a, b) = (i64::from(a), i64::from(b));

    if a == 0 {
        return position == b;
    }

    let difference = position - b;

    difference % a == 0 && difference / a >= 0
}

/// Parse the argument of `:nth-child()` and friends into `(a, b)`.
fn parse_nth(input: &str) -> Option<(i32, i32)> {
    let input: String = input
        .chars()
        .filter(|c| !c.is_whitespace())
        .collect::<String>()
        .to_ascii_lowercase();

    match input.as_str() {
        "" => return None,
        "odd" => return Some((2, 1)),
        "even" => return Some((2, 0)),
        _ => {}
    }

    let Some(n_pos) = input.find('n') else {
        return input.parse::<i32>().ok().map(|b| (0, b));
    };

    let a = match &input[..n_pos] {
        "" | "+" => 1,
        "-" => -1,
        digits => digits.parse::<i32>().ok()?,
    };

    let rest = &input[n_pos + 1..];

    let b = if rest.is_empty() {
        0
    } else if rest.starts_with('+') || rest.starts_with('-') {
        rest.parse::<i32>().ok()?
    } else {
        return None;
    };

    Some((a, b))
}

const MAX_SELECTOR_DEPTH: usize = 32;

struct Parser {
    chars: Vec<char>,
    pos: usize,
    depth: usize,
}

impl Parser {
    fn error(&self, message: &str) -> String {
        format!("Invalid selector: {message} at position {}", self.pos)
    }

    fn peek(&self) -> Option<char> {
        self.chars.get(self.pos).copied()
    }

    fn eat(&mut self, expected: char) -> bool {
        self.skip_whitespace();

        if self.peek() == Some(expected) {
            self.pos += 1;
            true
        } else {
            false
        }
    }

    fn skip_whitespace(&mut self) {
        while self.peek().is_some_and(char::is_whitespace) {
            self.pos += 1;
        }
    }

    fn is_ident_char(c: char) -> bool {
        c.is_alphanumeric() || matches!(c, '-' | '_') || !c.is_ascii()
    }

    fn parse_ident(&mut self) -> Result<String, String> {
        let start = self.pos;

        while self.peek().is_some_and(Self::is_ident_char) {
            self.pos += 1;
        }

        if start == self.pos {
            return Err(self.error("expected an identifier"));
        }

        Ok(self.chars[start..self.pos].iter().collect())
    }

    fn parse_complex(&mut self) -> Result<Complex, String> {
        let mut compounds = Vec::new();
        let mut combinators = Vec::new();

        self.skip_whitespace();
        compounds.push(self.parse_compound()?);

        loop {
            let before_whitespace = self.pos;
            self.skip_whitespace();
            let saw_whitespace = self.pos > before_whitespace;

            let combinator = match self.peek() {
                Some('>') => Some(Combinator::Child),
                Some('+') => Some(Combinator::Adjacent),
                Some('~') => Some(Combinator::Sibling),
                _ => None,
            };

            let combinator = if let Some(combinator) = combinator {
                self.pos += 1;
                self.skip_whitespace();
                combinator
            } else if saw_whitespace && !matches!(self.peek(), None | Some(',') | Some(')')) {
                Combinator::Descendant
            } else {
                break;
            };

            combinators.push(combinator);
            compounds.push(self.parse_compound()?);
        }

        Ok(Complex {
            compounds,
            combinators,
        })
    }

    fn parse_compound(&mut self) -> Result<Compound, String> {
        let mut compound = Compound::default();
        let mut consumed = false;

        if self.peek() == Some('*') {
            self.pos += 1;
            consumed = true;
        } else if self.peek().is_some_and(Self::is_ident_char) {
            compound.tag = Some(self.parse_ident()?.to_ascii_lowercase());
            consumed = true;
        }

        loop {
            match self.peek() {
                Some('#') => {
                    self.pos += 1;
                    compound.conditions.push(Condition::Id(self.parse_ident()?));
                }
                Some('.') => {
                    self.pos += 1;
                    compound
                        .conditions
                        .push(Condition::Class(self.parse_ident()?));
                }
                Some('[') => {
                    self.pos += 1;
                    compound.conditions.push(self.parse_attribute()?);
                }
                Some(':') => {
                    self.pos += 1;
                    self.parse_pseudo(&mut compound)?;
                }
                _ => break,
            }

            consumed = true;
        }

        if !consumed {
            return Err(self.error("expected a selector"));
        }

        Ok(compound)
    }

    fn parse_attribute(&mut self) -> Result<Condition, String> {
        self.skip_whitespace();
        let name = self.parse_ident()?.to_ascii_lowercase();
        self.skip_whitespace();

        let op = match self.peek() {
            Some(']') => {
                self.pos += 1;

                return Ok(Condition::Attr {
                    name,
                    op: AttrOp::Exists,
                    value: String::new(),
                    ignore_case: false,
                });
            }
            Some('=') => {
                self.pos += 1;
                AttrOp::Equals
            }
            Some(c @ ('~' | '|' | '^' | '$' | '*')) => {
                self.pos += 1;

                if self.peek() != Some('=') {
                    return Err(self.error("expected '='"));
                }

                self.pos += 1;

                match c {
                    '~' => AttrOp::Includes,
                    '|' => AttrOp::DashMatch,
                    '^' => AttrOp::Prefix,
                    '$' => AttrOp::Suffix,
                    _ => AttrOp::Substring,
                }
            }
            _ => return Err(self.error("malformed attribute selector")),
        };

        self.skip_whitespace();

        let value = match self.peek() {
            Some(quote @ ('"' | '\'')) => {
                self.pos += 1;
                let start = self.pos;

                while self.peek().is_some_and(|c| c != quote) {
                    self.pos += 1;
                }

                if self.peek().is_none() {
                    return Err(self.error("unterminated string"));
                }

                let value: String = self.chars[start..self.pos].iter().collect();
                self.pos += 1;
                value
            }
            _ => self.parse_ident()?,
        };

        self.skip_whitespace();

        let mut ignore_case = false;

        if matches!(self.peek(), Some('i' | 'I')) {
            self.pos += 1;
            ignore_case = true;
            self.skip_whitespace();
        }

        if self.peek() != Some(']') {
            return Err(self.error("expected ']'"));
        }

        self.pos += 1;

        Ok(Condition::Attr {
            name,
            op,
            value,
            ignore_case,
        })
    }

    fn parse_pseudo(&mut self, compound: &mut Compound) -> Result<(), String> {
        let name = self.parse_ident()?.to_ascii_lowercase();

        let nth = |a, b, from_end, of_type| Condition::Nth {
            a,
            b,
            from_end,
            of_type,
        };

        match name.as_str() {
            "first-child" => compound.conditions.push(nth(0, 1, false, false)),
            "last-child" => compound.conditions.push(nth(0, 1, true, false)),
            "only-child" => {
                compound.conditions.push(nth(0, 1, false, false));
                compound.conditions.push(nth(0, 1, true, false));
            }
            "first-of-type" => compound.conditions.push(nth(0, 1, false, true)),
            "last-of-type" => compound.conditions.push(nth(0, 1, true, true)),
            "only-of-type" => {
                compound.conditions.push(nth(0, 1, false, true));
                compound.conditions.push(nth(0, 1, true, true));
            }
            "root" => compound.conditions.push(Condition::Root),
            "nth-child" | "nth-last-child" | "nth-of-type" | "nth-last-of-type" => {
                let argument = self.parse_parenthesized_text()?;

                let (a, b) =
                    parse_nth(&argument).ok_or_else(|| self.error("invalid :nth-* argument"))?;

                compound.conditions.push(nth(
                    a,
                    b,
                    name.contains("last"),
                    name.ends_with("of-type"),
                ));
            }
            "not" => {
                if self.depth >= MAX_SELECTOR_DEPTH {
                    return Err(self.error("selector nesting depth limit exceeded"));
                }

                if self.peek() != Some('(') {
                    return Err(self.error("expected '(' after :not"));
                }

                self.pos += 1;
                self.depth += 1;

                let res = (|| {
                    let mut compounds = Vec::new();

                    loop {
                        self.skip_whitespace();
                        compounds.push(self.parse_compound()?);
                        self.skip_whitespace();

                        match self.peek() {
                            Some(',') => self.pos += 1,
                            Some(')') => {
                                self.pos += 1;
                                break;
                            }
                            _ => return Err(self.error("expected ')'")),
                        }
                    }
                    Ok(compounds)
                })();

                self.depth -= 1;

                compound.conditions.push(Condition::Not(res?));
            }
            other => {
                return Err(self.error(&format!("unsupported pseudo-class ':{other}'")));
            }
        }

        Ok(())
    }

    fn parse_parenthesized_text(&mut self) -> Result<String, String> {
        if self.peek() != Some('(') {
            return Err(self.error("expected '('"));
        }

        self.pos += 1;
        let start = self.pos;

        while self.peek().is_some_and(|c| c != ')') {
            self.pos += 1;
        }

        if self.peek().is_none() {
            return Err(self.error("expected ')'"));
        }

        let text: String = self.chars[start..self.pos].iter().collect();
        self.pos += 1;

        Ok(text)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn nth_expressions() {
        assert_eq!(parse_nth("odd"), Some((2, 1)));
        assert_eq!(parse_nth("even"), Some((2, 0)));
        assert_eq!(parse_nth("3"), Some((0, 3)));
        assert_eq!(parse_nth("n"), Some((1, 0)));
        assert_eq!(parse_nth("2n + 1"), Some((2, 1)));
        assert_eq!(parse_nth("-n+3"), Some((-1, 3)));
        assert_eq!(parse_nth("+2n-1"), Some((2, -1)));
        assert_eq!(parse_nth("2n+"), None);
        assert_eq!(parse_nth(""), None);

        // -n+3 matches positions 1..=3 only
        assert!(nth_matches(-1, 3, 1));
        assert!(nth_matches(-1, 3, 3));
        assert!(!nth_matches(-1, 3, 4));
        // 2n+1 matches odd positions
        assert!(nth_matches(2, 1, 5));
        assert!(!nth_matches(2, 1, 4));
    }

    #[test]
    fn rejects_bad_selectors() {
        for bad in [
            "",
            "div >",
            "a[",
            "a[href",
            ":nope",
            "a::before",
            "a,",
            ".",
            "#",
        ] {
            assert!(Selector::parse(bad).is_err(), "{bad:?} should fail");
        }
    }

    #[test]
    fn accepts_good_selectors() {
        for good in [
            "a",
            "*",
            "div.card > a[href^='/anime/']:not(.ad)",
            "ul li:nth-child(2n+1) a",
            "h1 + p ~ span",
            "a, b , c",
            "[data-id]",
            "input[type=text i]",
        ] {
            assert!(Selector::parse(good).is_ok(), "{good:?} should parse");
        }
    }
}
