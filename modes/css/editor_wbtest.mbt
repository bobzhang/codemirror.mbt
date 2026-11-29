///|
test "CSS honors raw starts and signed or past-end positions inside composed modes" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/css"),
  )
  for
    (line, start, pos, end, style) in [
      ("i(x", 3, -1, 1, Some("variable callee")),
      ("i(x", 0, -2, -1, None),
      ("a", 0, 3, 3, Some("tag")),
      ("😀xyz(", 1, 1, 5, Some("variable callee")),
      ("xx@MEDIA", 2, 2, 8, Some("def")),
    ] {
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = start
    let st = (m.start_state)(0)
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}

///|
test "a CSS comment consumes a virtual prefix before an empty visible line" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("text/css")),
  )
  ignore(state.token(@mode.StringStream::new("/*")))
  let empty = @mode.StringStream::new("")
  empty.pos = -1
  assert_eq(state.token(empty), Some("comment"))
  assert_eq(empty.pos, 0)
  let closer = @mode.StringStream::new("*/a")
  assert_eq(state.token(closer), Some("comment"))
  assert_eq(closer.pos, 2)
}
