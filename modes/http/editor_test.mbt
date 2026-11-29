///|
test "a delegated cursor before the buffer preserves match offsets" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("message/http"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("xxxHTTP/1.1")
  stream.pos = -8
  assert_eq(state.token(stream), Some("keyword"))
  assert_eq(stream.pos, 0)
  let status = @mode.StringStream::new("x201")
  status.pos = -3
  assert_eq(state.token(status), Some("positive success"))
  assert_eq(status.pos, 0)
}
