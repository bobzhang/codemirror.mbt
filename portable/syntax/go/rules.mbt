///|
/// Go's indentation as rules, laid out as gofmt does: brackets; `case` and
/// `default` labels at their `switch` or `select`'s level, and their bodies
/// one level in; labels such as `Outer:` one level out; a statement
/// continued after a binary operator, or a `.` at the end of a line, one
/// level in, but the block of a wrapped `if` or `for` one level in from the
/// statement. Lines inside a block comment or a
/// raw string are left as they are; a comment's line starting with `*`
/// lines up under the comment's first line.
fn rules() -> @syntax.IndentRules[State] {
  @syntax.IndentRules::new(
    indent_after=opens_body,
    continues=ends_unfinished,
    inside=facts => {
      if starts_with_label(facts) || is_label(facts) {
        Some(0)
      } else {
        None
      }
    },
    // `if a &&` / `b {`: the block is the `if`'s, one level in from it.
    statement_blocks=true,
    literal=state => {
      if state is (Comment | RawString) {
        Some(Pass)
      } else {
        None
      }
    },
    stars=state => state is Comment,
    // Closers and `default:` alone on a line, and a whole `case …:` label,
    // re-indent the line.
    electric=@syntax.Electric::new(words=["}", ")", "]", "default:"], patterns=[
      (case_label_source, case_label),
    ]),
  )
}

///|
/// Whether the line starts with the keyword `case` or `default`.
fn starts_with_label(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [first, ..] =>
      first.kind is Some(Keyword) &&
      facts.piece_text(first) is ("case" | "default")
    [] => false
  }
}

///|
/// Whether the line has a `:` piece: a `case` label's colon, when the line
/// starts with one.
fn has_colon(facts : @syntax.LineFacts) -> Bool {
  facts.pieces().iter().any(piece => facts.piece_text(piece) == ":")
}

///|
/// Whether the lines after this one are a body one level in: it ends with
/// a `:` (a `case` label, the last line of one split over lines, or a
/// label such as `Outer:`), or it is a whole `case` label with a statement
/// after it (`case 1: work()`).
fn opens_body(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [.., last] if facts.piece_text(last) == ":" => true
    [] => false
    _ => starts_with_label(facts) && has_colon(facts)
  }
}

///|
/// Whether the line is a label for `goto`, `break` or `continue`: a name
/// and a `:`. gofmt puts it one level out from the statements around it.
fn is_label(facts : @syntax.LineFacts) -> Bool {
  match facts.pieces() {
    [name, colon] =>
      !(name.kind is Some(Keyword)) &&
      facts.piece_text(colon) == ":" &&
      facts
      .piece_text(name)
      .iter()
      .all(c => c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '_'))
    _ => false
  }
}

///|
/// Whether the line leaves its statement unfinished: it ends with a binary
/// operator (not `++` or `--`) or a `.`, or it starts a `case` label whose
/// colon is on a later line. Go's semicolon rule makes any other line end
/// its statement.
fn ends_unfinished(facts : @syntax.LineFacts) -> Bool {
  if starts_with_label(facts) && !has_colon(facts) {
    return true
  }
  match facts.pieces() {
    [.., last] => {
      let text = facts.piece_text(last)
      text == "." || (last.kind is Some(Operator) && !(text is ("++" | "--")))
    }
    [] => false
  }
}

///|
/// A whole `case …:` label, as a JavaScript regular expression source.
let case_label_source : String = "^\\s*case .*:$"

///|
/// The portable test of `case_label_source`.
fn case_label(before : StringView) -> Bool {
  let mut i = 0
  while i < before.length() && before[i] is (' ' | '\t' | '\n' | '\r') {
    i += 1
  }
  let rest = before[i:]
  let n = rest.length()
  guard n >= 6 && rest[:5] == "case " && rest[n - 1] == ':' else {
    return false
  }
  for k in 5..<(n - 1) {
    if rest[k] is ('\n' | '\r' | '\u{2028}' | '\u{2029}') {
      return false
    }
  }
  true
}
