///|
test "continued shell substitutions keep the empty editor callback and copied stack" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("shell"))
  let state = @mode.start_state(m)
  ignore(state.token(@mode.StringStream::new("\"abc")))
  let copy = state.copy()
  let stream = @mode.StringStream::new("$v\"")
  assert_eq(copy.token(stream), Some("string"))
  assert_eq(stream.pos, 0)
  assert_eq(copy.token(stream), Some("def"))
  assert_eq(stream.pos, 2)
  assert_eq(state.token(@mode.StringStream::new("echo")), Some("string"))
}
