///|
test "XML editor tag names retain the exact host slice" {
  let mode = xml_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("xml"))
  let state = (mode.start_state)(0)
  let stream = @mode.StringStream::new("<😀x>")
  ignore(state.token(stream))
  stream.start = 2
  stream.pos = 3
  assert_eq(state.token(stream), Some("tag"))
  guard state.get("tagName") is String(name) else {
    fail("expected a tag name")
  }
  assert_eq(name.length(), 2)
  assert_eq(name[0], 0xDE00)
}
