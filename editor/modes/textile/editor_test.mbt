///|
test "Textile preserves the empty attribute and length callbacks before body text" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("textile"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("# item")
  assert_eq(state.token(stream), Some("variable-2"))
  stream.start = 1
  assert_eq(state.token(stream), Some("variable-2"))
  assert_eq(stream.pos, 1)
  assert_eq(state.token(stream), Some("variable-2"))
  assert_eq(stream.pos, 1)
  assert_eq(state.token(stream), Some("variable-2"))
  assert_eq(stream.pos, 6)
}
