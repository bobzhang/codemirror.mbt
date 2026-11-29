///|
test "delegated raw cursors match suffix literals and advance on an empty character read" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("mumps"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("x@")
  stream.pos = -1
  assert_eq(state.token(stream), Some("error"))
  assert_eq(stream.pos, 0)
  let number = @mode.StringStream::new("x82")
  number.pos = -2
  assert_eq(state.token(number), Some("number"))
  assert_eq(number.pos, 0)
}
