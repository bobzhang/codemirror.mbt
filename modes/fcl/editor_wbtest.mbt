///|
test "embedded FCL uses the complete current slice and signed cursors" {
  let mode = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("fcl"))
  for
    (line, start, pos, end, style) in [
      ("xif", 1, 2, 3, Some("keyword")),
      ("if", 0, 8, 8, Some("keyword")),
      ("😀.9", 1, 1, 2, Some("variable")),
      ("rule", 0, -1, 4, Some("keyword")),
      ("x", 0, -4, -3, Some("variable")),
    ] {
    let stream = @mode.StringStream::new(line)
    stream.start = start
    stream.pos = pos
    let st = (mode.start_state)(0)
    assert_eq(st.token(stream), style)
    assert_eq(stream.pos, end)
  }
}
