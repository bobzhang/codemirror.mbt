///|
test "embedded words use current(), visual columns and exact cursor offsets" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-ez80"),
  )
  for
    (line, start, pos, hidden, end, style) in [
      ("  xld", 2, 3, 0, 5, None),
      ("  ld", 2, 3, 0, 4, Some("keyword")),
      ("  ld", 2, 2, 2, 4, None),
      ("😀ld", 1, 2, 1, 4, None),
      ("a", 0, -2, 0, -1, None),
      ("", 0, 8, 0, 8, None),
    ] {
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    s.line_start = hidden
    let state = (mode.start_state)(0)
    assert_eq(state.token(s), style)
    assert_eq(s.pos, end)
  }
}
