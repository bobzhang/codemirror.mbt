///|
test "copied editor states retain independent quote and indentation state" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=3),
    @mode.ModeSpec::new("text/x-stsrc"),
  )
  let original = @mode.start_state(mode)
  assert_eq(original.token(@mode.StringStream::new("[")), Some("bracket"))
  let copy = original.copy()
  assert_eq(copy.token(@mode.StringStream::new("'open")), Some("string"))
  assert_eq(copy.indent("]", "]"), Some(3))
  assert_eq(original.indent("]", "]"), Some(0))
  assert_eq(original.token(@mode.StringStream::new("self")), Some("keyword"))
  assert_eq(copy.token(@mode.StringStream::new("self")), Some("string"))
}
