// Rust indentation as rules (`@syntax.IndentRules`), in rustfmt's layout.

///|
/// Rust's indentation rules, following rustfmt's layout: brackets (an
/// attribute's `#[` and `]` included); a line ending with a binary operator
/// or a match arm's `=>` carries its statement on, one level in, and so
/// does a line starting with `.` (a method chain) or a binary operator;
/// bounds after a `where` alone on its line go one level in, and carry the
/// `where` clause on, so that a `{` or `;` after them goes back to the
/// clause's level. Lines inside a block comment or a string that spans
/// lines are kept as they are.
fn rules() -> @syntax.IndentRules[State] {
  @syntax.IndentRules::new(
    // An attribute's own `#[` and `]` are meta.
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
/// `T: Clone`, `Self: Sized` or `'a: 'b` (but not a loop label, `'outer:`,
/// nor a path, `Foo::new`).
fn is_bound(facts : @syntax.LineFacts) -> Bool {
  guard facts.pieces() is [first, colon, next, ..] &&
    first.kind is Some(Type) &&
    facts.piece_text(colon) == ":" &&
    facts.piece_text(next) != ":" else {
    return false
  }
  // A lifetime's bound is another lifetime; a label is followed by a loop
  // or a block.
  !facts.piece_text(first).has_prefix("'") ||
  facts.piece_text(next).has_prefix("'")
}

///|
/// Whether the line ends with an operator that wants more on the next line:
/// a binary operator, `=`, a closure's `|x|` or a match arm's `=>`. (`?`,
/// `!`, ranges and `<`, `>` and `>>`, which may end type arguments, are
/// left out.)
fn ends_with_operator(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [.., last] =>
      last.kind is Some(Operator) &&
      !(facts.piece_text(last)
      is ("?" | "!" | ".." | "..=" | "..." | "<" | ">" | ">>"))
    [] => false
  }
}

///|
/// Whether the line carries on the statement above: it starts with `.` (a
/// method chain) or with a binary operator and a space, as rustfmt breaks
/// `a\n    && b`. A pattern's leading `|`, a range's `..`, the `>` closing
/// type parameters split over lines and prefix operators (`&x`, `*x`,
/// `-1`, `!x`) do not.
fn starts_with_operator(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [first, ..] =>
      match facts.piece_text(first) {
        "." => first.kind is Some(Punctuation)
        "|" | "!" | "?" | ".." | "..=" | "..." | ">" | ">>" => false
        _ =>
          first.kind is Some(Operator) &&
          facts.text.get(first.end) is (None | Some(' ' | '\t'))
      }
    [] => false
  }
}
