///|
fn tokens(line : String) -> Array[(Int32, Int32, String?)] {
  @modelica.State::new().tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "vocabulary is case-sensitive and operators keep exact UTF-16 spans" {
  assert_eq(tokens("Real sin model 😀"), [
    (0, 4, Some("atom")),
    (4, 5, None),
    (5, 8, Some("builtin")),
    (8, 9, None),
    (9, 14, Some("keyword")),
    (14, 15, None),
    (15, 17, Some("error")),
  ])
  for word in ["real", "SIN", "Model", "toString"] {
    assert_eq(tokens(word), [(0, word.length(), Some("variable"))])
  }
  for op in [":=", "<=", ">=", "==", "<>", ".+", ".-", ".*", "./", ".^"] {
    assert_eq(tokens(op), [(0, 2, Some("operator"))])
  }
  assert_eq(tokens(".5 12.e-"), [
    (0, 1, Some("operator")),
    (1, 2, Some("number")),
    (2, 3, None),
    (3, 8, Some("number")),
  ])
  let s = @modelica.State::new(word_styles={ "Custom": "atom" })
  assert_eq(s.tokenize_line("Custom Real")[0].style, Some("atom"))
  assert_eq(s.tokenize_line("Real")[0].style, Some("variable"))
}

///|
test "quoted identifiers must close on their own line" {
  assert_eq(tokens("'𠮷 a' 'open"), [
    (0, 6, Some("variable")),
    (6, 7, None),
    (7, 12, Some("error")),
  ])
  assert_eq(tokens("''"), [(0, 1, Some("error")), (1, 2, Some("error"))])
}

///|
test "comments and strings retain independent continuation and indentation state" {
  let s = @modelica.State::new(indent_unit=3)
  ignore(s.tokenize_line("package Outer"))
  ignore(s.tokenize_line("  model M"))
  ignore(s.tokenize_line("connector Pin"))
  assert_eq(s.indent("x"), Some(9))
  assert_eq(s.indent("initial algorithm"), Some(3))
  assert_eq(s.indent("a weekend"), Some(6))
  ignore(s.tokenize_line("/*"))
  assert_eq(s.indent("x"), None)
  assert_eq(s.tokenize_line("  */")[0].style, Some("comment"))
  assert_eq(s.indent("x"), Some(9))
  ignore(s.tokenize_line("\"string\\"))
  assert_eq(s.indent("end"), None)
  assert_eq(s.tokenize_line("\" end model")[0].end, 1)
  assert_eq(s.indent("x"), Some(9))
  ignore(s.tokenize_line(" // end"))
  ignore(s.tokenize_line("  end Pin;"))
  assert_eq(s.indent("x"), Some(6))
}

///|
test "multiline source keeps empty lines and UTF-16 scalar endpoints" {
  let parts = @modelica.tokenize("/*\r\n\r😀 */𠮷\n")
  assert_eq(parts[1], [])
  assert_eq(parts[2], [
    { start: 0, end: 5, style: Some("comment"), },
    { start: 5, end: 7, style: Some("error"), },
  ])
  assert_eq(parts[3], [])
}
