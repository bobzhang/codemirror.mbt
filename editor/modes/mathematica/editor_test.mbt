///|
test "delegated streams use the regex suffix and preserve copied comments" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("mathematica"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("x12")
  stream.pos = -2
  assert_eq(state.token(stream), Some("number"))
  assert_eq(stream.pos, 0)
  ignore(state.token(@mode.StringStream::new("(*")))
  let copy = state.copy()
  let close = @mode.StringStream::new("*)x")
  close.pos = -1
  assert_eq(copy.token(close), Some("comment"))
  assert_eq(close.pos, 2)
  assert_eq(state.token(@mode.StringStream::new("x")), Some("comment"))
}
