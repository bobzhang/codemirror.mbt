///|
test "copied Factor state retains independent pending capture lengths" {
  let state = @mode.start_state(
    @mode.get_mode(
      @mode.ModeConfig::new(),
      @mode.ModeSpec::new("text/x-factor"),
    ),
  )
  let stream = @mode.StringStream::new("M: Test name")
  assert_eq(state.token(stream), Some("keyword"))
  assert_eq(stream.pos, 2)
  let copy = state.copy()
  let detached = @mode.StringStream::new("x")
  assert_eq(copy.token(detached), None)
  assert_eq(detached.pos, 1)
  assert_eq(state.token(stream), None)
  assert_eq(stream.pos, 3)
  assert_eq(state.token(stream), Some("def"))
  assert_eq(stream.pos, 7)
}
