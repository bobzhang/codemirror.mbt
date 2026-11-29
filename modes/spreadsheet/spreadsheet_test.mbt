///|
fn tokens(
  state : @spreadsheet.State,
  line : String,
) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "formulas style functions, dot lookahead, ASCII errors and escaped names" {
  assert_eq(tokens(@spreadsheet.State::new(), "if.A(42a:\\sum+3)😀"), [
    ("if", Some("keyword")),
    (".", Some("atom")),
    ("A", Some("keyword")),
    ("(", Some("bracket")),
    ("42a", Some("error")),
    (":", Some("operator")),
    ("\\sum", Some("string-2")),
    ("+", Some("atom")),
    ("3", Some("number")),
    (")", Some("bracket")),
    ("😀", None),
  ])
}

///|
test "classes preserve escapes and re-read unconsumed delimiters" {
  let state = @spreadsheet.State::new()
  assert_eq(tokens(state, "[]"), [
    ("[", Some("bracket")),
    ("]", Some("bracket")),
  ])
  assert_eq(tokens(state, "[x\\]😀"), [
    ("[", Some("bracket")),
    ("x\\]😀", Some("operator")),
  ])
  assert_eq(tokens(state, "]"), [("]", Some("bracket"))])
  assert_eq(tokens(state, "[\\"), [("[", Some("bracket")), ("\\", Some("atom"))])
}

///|
test "quoted strings resume across blank lines and progress on Unicode line separators" {
  let state = @spreadsheet.State::new()
  assert_eq(tokens(state, "'\u{2028}𠮷"), [("'\u{2028}𠮷", Some("string"))])
  assert_eq(tokens(state, ""), [])
  assert_eq(tokens(state, "\u{2029}\\'x'😀"), [
    ("\u{2029}\\'x'", Some("string")),
    ("😀", None),
  ])
}
