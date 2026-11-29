///|
test "raw Octave callbacks keep an embedded UTF-16 cursor on its original unit" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("octave"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("😀'x")
  stream.start = 1
  stream.pos = 1
  assert_eq(state.token(stream), Some("variable"))
  assert_eq(stream.pos, 2)
  assert_eq(state.token(stream), Some("operator"))
  assert_eq(stream.pos, 3)
}
