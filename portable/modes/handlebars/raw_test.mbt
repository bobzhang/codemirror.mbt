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
