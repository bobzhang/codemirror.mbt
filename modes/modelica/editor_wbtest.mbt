///|
test "embedded token starts and signed cursors" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-modelica"),
  )
  for
    (line, start, pos, end, style) in [
      ("xmodel", 1, 2, 6, Some("keyword")),
      ("when x", -2, 1, 4, Some("variable")),
      ("Real", 0, 8, 8, Some("atom")),
      ("+x", 0, -2, -1, Some("error")),
      ("x", 1, 1, 1, Some("variable")),
    ] {
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    let st = (mode.start_state)(0)
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}
