///|
test "Solr continues a quoted value from a backed-up editor cursor" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-solr"),
  )
  let state = @mode.start_state(mode)
  assert_eq(state.token(@mode.StringStream::new("\"x\\")), Some("string"))
  let stream = @mode.StringStream::new("abcHello")
  stream.pos = -3
  stream.start = -3
  assert_eq(state.token(stream), Some("string"))
  assert_eq(stream.pos, 8)
}
