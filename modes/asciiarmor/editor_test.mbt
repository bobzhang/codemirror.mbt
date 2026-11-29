///|
test "embedded header and body streams can start before their buffer" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("application/pgp"),
  )
  let state = @mode.start_state(mode)
  let prefix = @mode.StringStream::new(" \t")
  prefix.pos = -1
  assert_eq(state.token(prefix), None)
  assert_eq(prefix.pos, 2)
  ignore(state.token(@mode.StringStream::new("-----BEGIN A-----")))
  ignore(state.blank_line())
  let stream = @mode.StringStream::new("A")
  stream.pos = -1
  assert_eq(state.token(stream), Some("error"))
  assert_eq(stream.pos, 0)
  assert_eq(state.token(stream), None)
  assert_eq(stream.pos, 1)
}
