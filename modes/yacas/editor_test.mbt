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
