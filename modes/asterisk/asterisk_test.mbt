///|
fn spans(line : String) -> Array[(Int32, Int32, String?)] {
  @asterisk.State::new().tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "empty fields change phase without adding empty standalone spans" {
  assert_eq(spans("exten => ,1,Answer()"), [
    (0, 5, Some("atom")),
    (5, 6, None),
    (6, 8, Some("strong")),
    (8, 9, None),
    (9, 11, Some("number")),
    (11, 12, None),
    (12, 18, Some("def strong")),
    (18, 19, None),
    (19, 20, None),
  ])
  assert_eq(spans("same => n,😀Test").last(), Some((10, 16, None)))
  assert_eq(spans("exten => x,1,$").last(), Some((13, 14, None)))
}

///|
test "directive flags survive malformed assignments and extension fields can cross lines" {
  let s = @asterisk.State::new()
  assert_eq(s.tokenize_line("same bad").last().unwrap().style, Some("error"))
  // "same" still selects the application phase for the subsequent assignment.
  let next = s.tokenize_line("exten = n,Answer()")
  assert_eq(next[6].style, Some("def strong"))
  let parts = @asterisk.tokenize(
    "include =>\r\n\rabc,def\nexten => id,1,\nWaIt",
  )
  assert_eq(parts[1], [])
  assert_eq(parts[2], [{ start: 0, end: 7, style: Some("tag"), }])
  assert_eq(parts[4][0].style, Some("def strong"))
}

///|
test "quotes and missing delimiters retain upstream boundaries" {
  assert_eq(spans("[missing"), [(0, 1, Some("header")), (1, 8, None)])
  assert_eq(spans("'one'"), [(0, 4, Some("string-2")), (4, 5, Some("string-2"))])
  assert_eq(spans("${𠮷}"), [(0, 5, Some("variable-3"))])
  assert_eq(spans("${x"), [(0, 1, Some("variable-3")), (1, 3, None)])
  assert_eq(spans("#exec 😀"), [(0, 8, Some("strong"))])
  assert_eq(spans("😀name"), [(0, 6, None)])
}

///|
test "block comments can close with trailing code and triple hyphens stay line comments" {
  let parts = @asterisk.tokenize(";-- open\n  --; foo\n;--- single\nexten")
  assert_eq(parts[1][0].style, None)
  assert_eq(parts[1][1], { start: 2, end: 5, style: Some("comment"), })
  assert_eq(parts[1].last().unwrap().style, None)
  assert_eq(parts[3][0].style, Some("atom"))
}
