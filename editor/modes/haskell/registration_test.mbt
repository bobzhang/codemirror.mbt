///|
test "the Haskell mode is registered by name and MIME type on every target" {
  let config = @mode.ModeConfig::new(indent_unit=2, tab_size=4)
  for spec in ["haskell", "text/x-haskell"] {
    let mode = @mode.get_mode(config, @mode.ModeSpec::new(spec))
    assert_eq(mode.name, "haskell", msg=spec)
    let state = @mode.start_state(mode)
    let stream = @mode.StringStream::new("{- a {- nested -} comment -} where")
    let styles = []
    while !stream.eol() {
      styles.push(state.token(stream))
      stream.start = stream.pos
    }
    debug_inspect(
      styles,
      content=(
        #|[Some("comment"), None, Some("keyword")]
      ),
    )
  }
}
