///|
test "editor delegation can start outside the line with a word already consumed" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-gas"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("eax")
  stream.pos = -1
  assert_eq(state.token(stream), None)
  assert_eq(stream.pos, 0)
  stream.pos = 3
  assert_eq(state.token(stream), Some("variable-2"))
  assert_eq(stream.pos, 3)
  ignore(state.token(@mode.StringStream::new("/*")))
  let copy = state.copy()
  let close = @mode.StringStream::new("*/eax")
  close.pos = -1
  assert_eq(copy.token(close), Some("comment"))
  assert_eq(close.pos, 2)
  assert_eq(state.token(@mode.StringStream::new("eax")), Some("comment"))
}
