///|
fn spans(s : @mirc.State, line : String) -> Array[(Int32, Int32, String?)] {
  s.tokenize_line(line).map(t => (t.start, t.end, t.style))
}

///|
test "commands, identifiers and escapes retain their original styles" {
  let s = @mirc.State::new()
  assert_eq(spans(s, "EcHo $ChAn $x.z:2"), [
    (0, 4, Some("keyword")),
    (4, 5, None),
    (5, 10, Some("keyword")),
    (10, 11, None),
    (11, 17, Some("builtin")),
  ])
  assert_eq(spans(s, "1.fOO_ <>! \"\"\""), [
    (0, 6, Some("number")),
    (6, 7, None),
    (7, 10, Some("operator")),
    (10, 11, None),
    (11, 13, Some("keyword")),
    (13, 14, Some("keyword")),
  ])
  assert_eq(spans(s, "Kick")[0].2, Some("keyword"))
  assert_eq(spans(s, "\\😀set"), [(0, 3, Some("number")), (3, 6, None)])
  assert_eq(spans(s, "\\\u{2028}"), [(0, 1, Some("number")), (1, 2, None)])
}

///|
test "function and variable parameter lists suppress line comments" {
  let s = @mirc.State::new()
  ignore(s.tokenize_line("$custom  ("))
  assert_eq(spans(s, ";word"), [(0, 5, None)])
  ignore(s.tokenize_line(")"))
  assert_eq(spans(s, ";word"), [(0, 5, Some("comment"))])
  ignore(s.tokenize_line("for("))
  assert_eq(spans(s, ";x"), [(0, 2, None)])
  ignore(s.tokenize_line(") if ("))
  assert_eq(spans(s, ";x"), [(0, 2, Some("comment"))])
  assert_eq(spans(s, "%abc𠮷,")[0], (0, 6, Some("string")))
}

///|
test "comment and unparsed blocks close only on a complete delimiter in a token" {
  let s = @mirc.State::new()
  assert_eq(spans(s, "/*x"), [(0, 3, Some("comment"))])
  assert_eq(spans(s, "  *"), [(0, 2, None), (2, 3, Some("comment"))])
  assert_eq(spans(s, "/"), [(0, 1, Some("comment"))])
  assert_eq(spans(s, "*/set"), [
    (0, 2, Some("comment")),
    (2, 5, Some("keyword")),
  ])
  assert_eq(spans(s, "; ( (x"), [(0, 6, Some("meta"))])
  assert_eq(spans(s, "))) ;"), [(0, 5, Some("meta"))])
  assert_eq(spans(s, "  ) ) ;set"), [
    (0, 2, None),
    (2, 7, Some("meta")),
    (7, 10, Some("keyword")),
  ])
  assert_eq(@mirc.tokenize(";\r\n\r😀\n").map(row => row.length()), [
    1, 0, 1, 0,
  ])
}
