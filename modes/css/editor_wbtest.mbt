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
