///|
test "word classification uses an embedded stream's token start" {
  let mode = lua_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("lua"))
  for
    (line, start, pos, end, style) in [
      ("xreturn", 1, 2, 7, Some("keyword")),
      ("io😀open", 0, 4, 8, Some("variable")),
      ("io\u{2028}open", 0, 3, 7, Some("variable")),
      ("mathXabs", 0, 5, 8, Some("builtin")),
      ("if", 0, 4, 4, Some("keyword")),
      ("a", 3, 3, 3, Some("variable-2")),
      ("x", 0, -2, -1, None),
    ] {
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    let state = (mode.start_state)(0)
    assert_eq(state.token(s), style)
    assert_eq(s.pos, end)
  }
}
