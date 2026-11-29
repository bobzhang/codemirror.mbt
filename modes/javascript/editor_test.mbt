///|
test "JavaScript extension callbacks preserve a parent's raw token start" {
  let m = @javascript.javascript_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("javascript"),
  )
  let state = @mode.start_state(m)
  let delegated = @mode.StringStream::new("😀return")
  delegated.start = 1
  delegated.pos = 2
  assert_eq(state.token(delegated), Some("variable"))
  assert_eq(delegated.pos, 8)
  let raw = @mode.StringStream::new("😀=>x")
  raw.start = 1
  raw.pos = 1
  assert_eq(state.token(raw), Some("variable"))
  assert_eq(raw.pos, 2)
}
