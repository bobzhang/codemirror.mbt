///|
test "raw Oz signature callbacks can change phase before consuming a character" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("oz"))
  let state = @mode.start_state(m)
  let line = @mode.StringStream::new("class 😀")
  assert_eq(state.token(line), Some("keyword"))
  line.start = line.pos
  assert_eq(state.token(line), None)
  line.start = line.pos
  assert_eq(state.token(line), Some("variable-3"))
  assert_eq(line.pos, 6)
  assert_eq(state.token(line), Some("variable"))
  assert_eq(line.pos, 7)
}

///|
test "a negative Oz comment cursor consumes one empty unit and resumes on the next callback" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("oz"))
  let state = @mode.start_state(m)
  ignore(state.token(@mode.StringStream::new("/*")))
  let line = @mode.StringStream::new("*/x")
  line.pos = -1
  line.start = -1
  assert_eq(state.token(line), Some("comment"))
  assert_eq(line.pos, 0)
  assert_eq(state.token(line), Some("comment"))
  assert_eq(line.pos, 2)
}
