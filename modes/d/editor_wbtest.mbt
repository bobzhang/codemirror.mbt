///|
test "D editor reads the supplied word start and signed raw cursor" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-d"),
  )
  for
    (line, start, pos, end, style) in [
      ("xwhile", 1, 3, 6, "keyword"),
      ("xint", 1, 8, 8, "builtin"),
      ("😀while", 1, 1, 7, "variable"),
      ("z", 0, -3, -2, "variable"),
    ] {
    let state = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(state.token(s), Some(style))
    assert_eq(s.pos, end)
  }
}
