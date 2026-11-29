///|
test "an embedded spreadsheet mode preserves zero-width transitions and separate state copies" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("spreadsheet"),
  )
  let state = @mode.start_state(mode)
  ignore(state.token(@mode.StringStream::new("[")))
  let saved = state.copy()
  let line = @mode.StringStream::new("]")
  assert_eq(state.token(line), Some("operator"))
  assert_eq(line.pos, 0)
  assert_eq(state.token(line), Some("bracket"))
  assert_eq(line.pos, 1)
  assert_eq(saved.token(@mode.StringStream::new("abc")), Some("operator"))
  let outside = @mode.StringStream::new("x1")
  outside.pos = -1
  assert_eq(state.token(outside), Some("error"))
  assert_eq(outside.pos, 2)
}
