///|
test "the Go mode is registered by name and MIME type on every target" {
  let config = @mode.ModeConfig::new(indent_unit=2, tab_size=4)
  for spec in ["go", "text/x-go"] {
    let mode = @mode.get_mode(config, @mode.ModeSpec::new(spec))
    assert_eq(mode.name, "go", msg=spec)
    let stream = @mode.StringStream::new("func")
    assert_eq(@mode.start_state(mode).token(stream), Some("keyword"), msg=spec)
  }
}
