///|
test "nested ECL uses the parent token prefix for data types" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("ecl"))
  let state = @mode.start_state(m)
  let stream = @mode.StringStream::new("STRING12")
  stream.pos = 4
  assert_eq(state.token(stream), Some("variable-3"))
  assert_eq(stream.pos, 8)
  let copy = state.copy()
  ignore(copy.token(@mode.StringStream::new("/*")))
  assert_eq(state.token(@mode.StringStream::new("if")), Some("keyword"))
}
