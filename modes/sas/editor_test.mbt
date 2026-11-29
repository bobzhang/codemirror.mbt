///|
test "embedded SAS comments use the parent start column and state copies are independent" {
  let mode = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("sas"))
  let state = @mode.start_state(mode)
  let s = @mode.StringStream::new("\t*x")
  s.pos = 1
  s.start = 0
  assert_eq(state.token(s), Some("operator"))
  s.start = 1
  s.pos = 1
  assert_eq(state.token(s), Some("comment"))
  assert_eq(s.pos, 3)
  assert_eq(state.token(@mode.StringStream::new("\"")), Some("string"))
  let copy = state.copy()
  assert_eq(copy.token(@mode.StringStream::new("end\"")), Some("string"))
  assert_eq(state.token(@mode.StringStream::new("next")), Some("string"))
  assert_eq(copy.token(@mode.StringStream::new("next")), None)
}
