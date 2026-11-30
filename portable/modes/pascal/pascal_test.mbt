///|
fn spans(
  state : @pascal.State,
  line : String,
) -> Array[(Int32, Int32, String?)] {
  state.tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "upstream Pascal words, punctuation, numbers and operators" {
  let state = @pascal.State::new()
  assert_eq(spans(state, "BeGiN(42.0); NULL"), [
    (0, 5, Some("keyword")),
    (5, 6, None),
    (6, 10, Some("number")),
    (10, 11, None),
    (11, 12, None),
    (12, 13, None),
    (13, 17, Some("atom")),
  ])
  assert_eq(spans(state, "#notmeta"), [(0, 8, Some("variable"))])
  assert_eq(spans(state, "x:=+-2"), [
    (0, 1, Some("variable")),
    (1, 2, None),
    (2, 5, Some("operator")),
    (5, 6, Some("number")),
  ])
}

///|
test "Pascal comments and escaped strings continue across lines" {
  let state = @pascal.State::new()
  assert_eq(spans(state, "{😀"), [(0, 3, Some("comment"))])
  assert_eq(spans(state, "  }end"), [
    (0, 2, None),
    (2, 3, Some("comment")),
    (3, 6, Some("keyword")),
  ])
  assert_eq(spans(state, "(* x"), [(0, 4, Some("comment"))])
  assert_eq(spans(state, ""), [])
  assert_eq(spans(state, " y*)//ok"), [
    (0, 1, None),
    (1, 4, Some("comment")),
    (4, 8, Some("comment")),
  ])
  assert_eq(spans(state, "'a\\"), [(0, 3, Some("string"))])
  assert_eq(spans(state, "  b'"), [(0, 2, None), (2, 4, Some("string"))])
  assert_eq(spans(state, "end"), [(0, 3, Some("keyword"))])
}

///|
test "standalone Pascal keeps supplementary scalars whole at UTF-16 offsets" {
  assert_eq(@pascal.tokenize("😀end+𠮷\r\n'{😀}'\r"), [
    [
      { start: 0, end: 5, style: Some("variable"), },
      { start: 5, end: 6, style: Some("operator"), },
      { start: 6, end: 8, style: Some("variable"), },
    ],
    [{ start: 0, end: 6, style: Some("string"), }],
    [],
  ])
}
