///|
fn tokens(state : @turtle.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "directives, names, punctuation and grouped operators" {
  let state = @turtle.State::new()
  assert_eq(tokens(state, "@pReFiX n: X a A"), [
    ("@pReFiX", Some("meta")),
    (" ", None),
    ("n", Some("variable-3")),
    (":", Some("operator")),
    (" ", None),
    ("X", Some("comment")),
    (" ", None),
    ("a", Some("meta")),
    (" ", None),
    ("A", Some("meta")),
  ])
  assert_eq(tokens(state, "<=&| <wik😀i> .")[0], ("<=&|", None))
  assert_eq(tokens(state, "<unterminated")[0], ("<unterminated", Some("atom")))
  assert_eq(tokens(state, "<\u{a0}word")[0], ("<", None))
  assert_eq(tokens(state, "İBASE")[0], ("İBASE", Some("keyword")))
}

///|
test "literal continuations, ECMAScript whitespace and scalar-aligned offsets" {
  let state = @turtle.State::new()
  assert_eq(tokens(state, "'open\\'😀")[0], ("'open\\'😀", Some("string")))
  assert_eq(tokens(state, "\u{feff}# next'")[1], ("# next'", Some("string")))
  assert_eq(tokens(state, "# end")[0], ("# end", Some("comment")))
  let spans = state.tokenize_line("😀abc:")
  assert_eq(spans[0].start, 0)
  assert_eq(spans[0].end, 2)
  assert_eq(spans[1].end, 5)
  assert_eq(spans[1].style, Some("variable-3"))
  let lines = @turtle.tokenize("@base\r\n\r<x>\n")
  assert_eq(lines.length(), 4)
  assert_eq(lines[1], [])
}
