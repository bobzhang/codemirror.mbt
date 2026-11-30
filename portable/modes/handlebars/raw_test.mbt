///|
test "raw Handlebars callbacks preserve parent delimiters and independent copies" {
  let s = @handlebars.RawTags::new()
  let line = "{{../! true}}"
  assert_eq(s.read(line, 0), (2, Some("tag")))
  let copy = s.copy()
  assert_eq(s.read(line, 2), (3, None))
  assert_eq(s.read(line, 3), (4, None))
  assert_eq(copy.read("}}", 0), (2, Some("tag")))
  assert_eq(copy.state_name(), "start")
  assert_eq(s.state_name(), "handlebars")
}

///|
test "bare path callbacks reuse a run and recheck a replaced line" {
  let state = @handlebars.RawTags::new()
  let line = "{{" + "../".repeat(4096) + "!}}"
  assert_eq(state.read(line, 0), (2, Some("tag")))
  for pos in 2..<(line.length() - 3) {
    assert_eq(state.read(line, pos), (pos + 1, None))
  }
  let incomplete = "{{../../!}}"
  assert_eq(state.read(incomplete, 2), (3, None))
  let named = "{{../foo!}}"
  assert_eq(state.read(named, 5), (8, Some("variable-2")))
  assert_eq(state.read(named, 2), (8, Some("variable-2")))
}
