///|
test "delegated Gherkin words use a suffix match and tables copy independently" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("gherkin"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("xFeature:")
  stream.pos = -8
  assert_eq(state.token(stream), Some("keyword"))
  assert_eq(stream.pos, 0)
  ignore(state.token(@mode.StringStream::new("Examples:")))
  ignore(state.token(@mode.StringStream::new("|x")))
  let copy = state.copy()
  ignore(copy.token(@mode.StringStream::new("done")))
  let field = @mode.StringStream::new("|é")
  field.pos = 1
  assert_eq(state.token(field), Some("header"))
}
