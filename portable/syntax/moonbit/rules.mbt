// MoonBit indentation as rules (`@syntax.IndentRules`).

///|
/// MoonBit's indentation rules, close to how `moon fmt` lays code out:
/// brackets; a line ending with a binary operator, `=`, `=>` or `->` (a
/// `let x =` value, a `match` arm's body on the next line) continued one
/// level in; a pipeline line starting with `|>` and a chain line starting
/// with `.` or `..` one level in; a `{` that ends a condition spanning lines
/// (`if a &&` then `b {`) belonging to the `if`; and a `#|` or `$|` string
/// line lining up with the one above it. As `moon fmt` does, continued lines
/// hang one level in only after a keyword such as `let`, `if` or `return`,
/// or an assignment; a bare expression's stay under it, and a `while`
/// condition's line up after `while`. MoonBit has no block comments,
/// and its strings end at the line end, so no line is left as it is.
fn rules() -> @syntax.IndentRules[State] {
  @syntax.IndentRules::new(
    continues=ends_unfinished,
    continued=starts_continuation,
    joins=ends_with_condition,
    lines_up=starts_block_string,
    hang~,
    assigns=ends_with_assignment,
    // Closers alone on a line, the start of a pipeline or chain line, and
    // the markers of a multi-line string re-indent the line.
    electric=@syntax.Electric::new(words=["}", "]", ")", "|>", ".", "#|", "$|"]),
  )
}

///|
/// Whether `piece` is a `#|` or `$|` multi-line string, which runs to the
/// end of the line.
fn is_block_string(facts : @syntax.LineFacts, piece : @syntax.Piece) -> Bool {
  piece.kind is Some(String) && facts.piece_text(piece) is ['#' | '$', '|', ..]
}

///|
/// Whether the line starts with a `#|` or `$|` string: one line of a
/// multi-line string.
fn starts_block_string(facts : @syntax.LineFacts) -> Bool {
  facts.pieces() is [first, ..] && is_block_string(facts, first)
}

///|
/// Whether the line leaves its statement unfinished: it ends with a binary
/// operator, `=`, `=>` or `->` (not a postfix `?` or `!`), or with `match`
/// before its subject, or with a `#|` string after code (`let s = #|a`),
/// whose later lines go one level in.
fn ends_unfinished(facts : @syntax.LineFacts) -> Bool {
  let pieces = facts.pieces()
  guard pieces.last() is Some(last) else { return false }
  if last.kind is Some(Operator) {
    return !(facts.piece_text(last) is ("?" | "!" | "~"))
  }
  if ends_with_match(facts) {
    return true
  }
  // A `#|` string runs to the end of the line, in pieces with `$|`.
  for k in 1..<pieces.length() {
    if is_block_string(facts, pieces[k]) {
      return true
    }
  }
  false
}

///|
/// Whether the line ends with a logical or comparison operator, or `match`:
/// a condition or a subject goes on, and a `{` ending it belongs to the
/// line it started on.
fn ends_with_condition(facts : @syntax.LineFacts) -> Bool {
  ends_with_match(facts) ||
  (
    facts.pieces() is [.., last] &&
    last.kind is Some(Operator) &&
    facts.piece_text(last)
    is ("&&" | "||" | "==" | "!=" | "<" | ">" | "<=" | ">=")
  )
}

///|
/// Whether the line ends with the keyword `match`, its subject on the next
/// line.
fn ends_with_match(facts : @syntax.LineFacts) -> Bool {
  facts.pieces() is [.., last] &&
  last.kind is Some(Keyword) &&
  facts.piece_text(last) == "match"
}

///|
/// Whether the line ends with `=`, `=>` or a compound assignment: the next
/// line starts a value.
fn ends_with_assignment(facts : @syntax.LineFacts) -> Bool {
  facts.pieces() is [.., last] &&
  last.kind is Some(Operator) &&
  is_assignment(facts.piece_text(last))
}

///|
/// The keywords that, outside brackets on a statement's first line, make
/// its continued lines hang one level in.
let constructs : @syntax.WordSet = @syntax.WordSet::new([
  "if", "else", "while", "for", "guard", "let", "const", "return", "raise", "match",
  "try", "loop", "defer",
])

///|
/// How far a statement's continued lines go past its first line, as
/// `moon fmt` lays them out: one `unit` after a keyword such as `let`, `if`
/// or `return` (an arm's guard `if` too), or an assignment (`x =`, `+=`,
/// an arm's `=>`), outside brackets; up after `while`, lined up with the
/// condition; and none for a bare expression.
fn hang(facts : @syntax.LineFacts, unit : Int32) -> Int32 {
  let pieces = facts.pieces()
  if pieces is [first, second, ..] &&
    first.kind is Some(Keyword) &&
    facts.piece_text(first) == "while" {
    return facts.column(second.start) - facts.indent
  }
  let mut depth = 0
  for piece in pieces {
    let text = facts.piece_text(piece)
    match piece.kind {
      Some(Punctuation) =>
        match text {
          "(" | "[" | "{" => depth += 1
          ")" | "]" | "}" => depth -= 1
          _ => ()
        }
      Some(Keyword) if depth <= 0 && constructs.contains(text) => return unit
      Some(Operator) if depth <= 0 && is_assignment(text) => return unit
      _ => ()
    }
  }
  0
}

///|
/// Whether `op` is `=`, `=>` or a compound assignment such as `+=`.
fn is_assignment(op : StringView) -> Bool {
  match op {
    "=" | "=>" => true
    "==" | "!=" | "<=" | ">=" | "..=" => false
    [_, .., '='] => true
    _ => false
  }
}

///|
/// Whether the line carries on the statement above: it starts with a
/// pipeline's `|>`, or a chain's `.` or `..` (but a line starting with
/// `..` and ending with `,` is a spread, `..xs,`, in a list).
fn starts_continuation(facts : @syntax.LineFacts) -> Bool {
  let pieces = facts.pieces()
  guard pieces is [first, ..] else { return false }
  match facts.piece_text(first) {
    "|>" | "." => true
    ".." =>
      !(pieces is [.., last] &&
      last.kind is Some(Punctuation) &&
      facts.piece_text(last) == ",")
    _ => false
  }
}
