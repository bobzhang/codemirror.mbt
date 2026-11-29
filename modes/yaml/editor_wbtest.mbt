///|
test "embedded YAML token calls retain signed and past-end cursors" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("yaml"),
  )
  for
    (line, pos, start, end, style) in [
      ("xx---", -3, -3, 0, Some("def")),
      ("xx'x'", -3, 0, 0, Some("string")),
      ("😀[", -1, 0, 0, Some("meta")),
      ("abc", -6, 0, -5, None),
      ("abc", 5, 0, 5, None),
    ] {
    let stream = @mode.StringStream::new(line)
    stream.pos = pos
    stream.line_start = start
    let state = (mode.start_state)(0)
    assert_eq(state.token(stream), style)
    assert_eq(stream.pos, end)
  }
}

///|
test "embedded streams can replace or rewind the line between key probes" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("yaml"))
  let state = (m.start_state)(0)
  let stream = @mode.StringStream::new("abcdef")
  assert_eq(state.token(stream), None)
  stream.string = "xy: 0"
  assert_eq(state.token(stream), Some("atom"))
  assert_eq(stream.pos, 2)
  stream.pos = 0
  assert_eq(state.token(stream), Some("atom"))
  assert_eq(stream.pos, 2)
}
