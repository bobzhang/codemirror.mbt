///|
test "embedded dialplan stream positions and raw current-token spelling" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("asterisk"),
  )
  for
    (line, start, pos, end, style) in [
      ("xexten", 1, 2, 6, Some("atom")),
      ("exten", 0, 8, 8, Some("atom")),
      ("exten", 0, -1, 5, Some("atom")),
      ("😀exten", 1, 1, 7, None),
      ("a", 0, -3, -2, None),
    ] {
    let stream = @mode.StringStream::new(line)
    stream.start = start
    stream.pos = pos
    let st = (m.start_state)(0)
    assert_eq(st.token(stream), style)
    assert_eq(stream.pos, end)
  }
}
