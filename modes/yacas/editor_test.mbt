///|
test "invalid Yacas editor input advances to the next token" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("text/x-yacas")),
  )
  let stream = @mode.StringStream::new("😀+1")
  for style in ["error", "error", "operator", "number"] {
    let pos = stream.pos
    stream.start = pos
    assert_eq(state.token(stream), Some(style))
    assert_eq(stream.pos, pos + 1)
  }
}

///|
test "virtual negative cursor makes progress and EOL probes retain the backed-up offset" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("yacas")),
  )
  let empty = @mode.StringStream::new("")
  empty.pos = -1
  empty.start = -1
  assert_eq(state.token(empty), Some("error"))
  assert_eq(empty.pos, 0)
  let end = @mode.StringStream::new(" ")
  end.pos = 1
  end.start = 1
  assert_eq(state.token(end), Some("error"))
  assert_eq(end.pos, 0)
}
