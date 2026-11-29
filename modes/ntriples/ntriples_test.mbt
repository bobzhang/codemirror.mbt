///|
fn spans(line : String) -> Array[(Int32, Int32, String?)] {
  @ntriples.tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "IRI fragments and blank nodes consume their own delimiters" {
  assert_eq(spans("<😀#名> _:b ."), [
    (0, 3, Some("variable")),
    (3, 5, Some("variable-2")),
    (5, 6, Some("variable")),
    (6, 7, None),
    (7, 11, Some("builtin")),
    (11, 12, None),
  ])
  assert_eq(spans("<#>"), [
    (0, 1, Some("variable")),
    (1, 2, Some("variable-2")),
    (2, 3, Some("variable")),
  ])
}

///|
test "language tags and datatypes follow a quoted literal" {
  assert_eq(spans("\"😀\"@en ."), [
    (0, 4, Some("string")),
    (4, 8, Some("string-2")),
    (8, 9, None),
  ])
  assert_eq(spans("\"v\"^^<𠮷>."), [
    (0, 3, Some("string")),
    (3, 9, Some("variable")),
    (9, 10, None),
  ])
}

///|
test "incomplete terms stop at end of line and do not affect the next line" {
  for
    (term, style) in [
      ("<open", "variable"),
      ("#锚", "variable-2"),
      ("_:b", "builtin"),
      ("\"literal", "string"),
      ("@en", "string-2"),
      ("^", "variable"),
      ("^>x", "variable"),
      ("^^<type", "variable"),
    ] {
    assert_eq(spans(term), [(0, term.length(), Some(style))])
  }
  assert_eq(@ntriples.tokenize("<\r\n\r😀\n"), [
    [{ start: 0, end: 1, style: Some("variable"), }],
    [],
    [{ start: 0, end: 2, style: None, }],
    [],
  ])
}
