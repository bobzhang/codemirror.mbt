///|
fn tokens(state : @gherkin.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "dialects, inline placeholders and scenario-dependent keyword priority" {
  let s = @gherkin.State::new()
  assert_eq(tokens(s, "功能:😀"), [
    ("功能:", Some("keyword")),
    ("😀", None),
  ])
  assert_eq(tokens(s, "Scenario Outline: <name>"), [
    ("Scenario Outline:", Some("keyword")),
    (" <name>", Some("variable")),
  ])
  assert_eq(tokens(s, "  Given <𠮷>"), [
    ("  Given ", Some("keyword")),
    ("<𠮷>", Some("variable")),
  ])
  assert_eq(tokens(s, "@tag  #ok"), [
    ("@tag", Some("tag")),
    ("  #ok", Some("comment")),
  ])
}

///|
test "table header, body and doc string transitions survive incremental input" {
  let s = @gherkin.State::new()
  ignore(s.tokenize_line("Feature:"))
  ignore(s.tokenize_line("Examples:"))
  assert_eq(tokens(s, "| names |"), [
    ("|", Some("bracket")),
    (" names ", Some("header")),
    ("|", Some("bracket")),
  ])
  assert_eq(tokens(s, "  | x |"), [
    ("  | ", Some("bracket")),
    ("x ", Some("string")),
    ("|", Some("bracket")),
  ])
  assert_eq(tokens(s, "Given x"), [("Given ", Some("keyword")), ("x", None)])
  assert_eq(tokens(s, "\"\"\""), [("\"\"\"", Some("string"))])
  assert_eq(tokens(s, ""), [])
  assert_eq(tokens(s, "abc\u{2028}def"), [
    ("abc", Some("string")),
    ("\u{2028}def", Some("string")),
  ])
  assert_eq(tokens(s, " \"\"\""), [(" \"\"\"", Some("string"))])
}
