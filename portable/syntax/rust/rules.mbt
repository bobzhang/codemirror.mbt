// Rust indentation as rules (`@syntax.IndentRules`), in rustfmt's layout.

///|
/// Rust's indentation rules, following rustfmt's layout: brackets (an
/// attribute's `#[` and `]` included); a line ending with a binary operator
/// or a match arm's `=>` carries its statement on, one level in, and so
/// does a line starting with `.` (a method chain) or a binary operator;
/// bounds after a `where` alone on its line go one level in, and carry the
/// `where` clause on, so that a `{` or `;` after them goes back to the
/// clause's level. Lines inside a block comment or a string that spans
/// lines are kept as they are, except that a block comment's line starting
/// with `*` lines up under the comment's first line.
fn rules() -> @syntax.IndentRules[State] {
  @syntax.IndentRules::new(
    // An attribute's own `#[` is meta, and so is its `]` on the same line.
    structural=[Punctuation, Meta],
    indent_after=is_where,
    continues=ends_with_operator,
    continued=facts => starts_with_operator(facts) || is_bound(facts),
    // On Enter a line inside one takes the previous line's indentation.
    literal=state => if state is Code { None } else { Some(Pass) },
    stars=state => state is Comment(_),
    // Closers and `{` alone on a line, and the start of a method chain's
    // line: `.`, and a struct update's `..`, which takes back the
    // indentation its first `.` added.
    electric=@syntax.Electric::new(words=["{", "}", ")", "]", ".", ".."]),
  )
}

///|
/// Whether the line is the keyword `where` alone: the bounds after it go
/// one level in.
fn is_where(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [only] => only.kind is Some(Keyword) && facts.piece_text(only) == "where"
    _ => false
  }
}

///|
/// Whether the line starts with a bound, as a `where` clause's lines do:
/// `T: Clone`, `I::Item: Debug`, `Vec<T>: Send`, `for<'a> &'a T: Trait`,
/// `DB: Database` (an all-caps name the mode reads as a constant) or
/// `'a: 'b`. Not a loop label, `'outer: loop`, a path, `Foo::new()`, a
/// field named by a primitive type, `str: &str`, nor a pattern or a
/// struct literal, `Foo::A => x`, `Foo { a: 1 }`.
fn is_bound(facts : @syntax.LineFacts) -> Bool {
  let pieces = facts.pieces()
  guard pieces is [first, ..] else { return false }
  let lifetime = facts.piece_text(first).has_prefix("'")
  let named = first.kind is Some(Type | Variable) &&
    facts.text.get(first.start) is Some('A'..<='Z')
  let hrtb = first.kind is Some(Keyword) && facts.piece_text(first) == "for"
  guard lifetime || named || hrtb else { return false }
  // Type arguments' depth: a `,` inside them is part of the type.
  let mut depth = 0
  for k, piece in pieces {
    match facts.piece_text(piece) {
      "<" => depth += 1
      ">" => depth -= 1
      // `::` is two pieces; the bound's `:` stands alone.
      ":" if facts.text.get(piece.start - 1) != Some(':') &&
        facts.text.get(piece.end) != Some(':') => {
        guard depth == 0 && pieces.get(k + 1) is Some(next) else {
          return false
        }
        // A lifetime's bound is another lifetime; a label is followed by a
        // loop or a block.
        return !lifetime || facts.piece_text(next).has_prefix("'")
      }
      ":" | "&" => ()
      _ =>
        if depth == 0 && piece.kind is Some(Punctuation | Operator) {
          return false
        }
    }
  }
  false
}

///|
/// Whether the line ends with an operator that wants more on the next line:
/// a binary operator, `=`, a closure's `|x|` or a match arm's `=>`. (`?`,
/// `!`, ranges, a macro repetition's `)*` or `)+`, and `<`, `>` and `>>`,
/// which may end type arguments, are left out.)
fn ends_with_operator(facts : @syntax.LineFacts) -> Bool {
  guard facts.pieces() is [.., last] && last.kind is Some(Operator) else {
    return false
  }
  match facts.piece_text(last) {
    "!" | ".." | "..=" | "..." | "<" | ">" | ">>" => false
    // `$(...)*` and `$(...),+`.
    "*" | "+" => !(facts.text.get(last.start - 1) is Some(')' | ','))
    // `x?`, and `x??`, which is one token.
    text => !text.iter().all(c => c == '?')
  }
}

///|
/// Whether the line carries on the statement above: it starts with `.` (a
/// method chain) or with a binary operator and a space, as rustfmt breaks
/// `a\n    && b`. A pattern's leading `|`, a range's `..`, the `>` closing
/// type parameters split over lines and prefix operators (`&x`, `*x`,
/// `-1`, `!x`) do not, nor does a closure `||` passed as an argument
/// (`|| {`, or a line ending with `,`).
fn starts_with_operator(facts : @syntax.LineFacts) -> Bool {
  let pieces = facts.pieces()
  guard pieces is [first, ..] else { return false }
  match facts.piece_text(first) {
    "." => first.kind is Some(Punctuation)
    "|" | "!" | "?" | ".." | "..=" | "..." | ">" | ">>" => false
    "||" if closure_argument(facts, pieces) => false
    _ =>
      first.kind is Some(Operator) &&
      facts.text.get(first.end) is (None | Some(' ' | '\t'))
  }
}

///|
/// Whether a line starting with `||` is a closure passed as an argument:
/// `|| {`, or a line ending with `,`.
fn closure_argument(
  facts : @syntax.LineFacts,
  pieces : Array[@syntax.Piece],
) -> Bool {
  let text = (k : Int32) => pieces.get(k).map(p => facts.piece_text(p))
  text(1) == Some("{") || text(pieces.length() - 1) == Some(",")
}
