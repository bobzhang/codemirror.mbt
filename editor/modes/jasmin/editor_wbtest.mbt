///|
test "closing brackets are electric, and annotations are not indented" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=4),
    @mode.ModeSpec::new("text/x-jasmin"),
  )
  let ei = mode.electric_input.unwrap()
  for entry in [("  }", true), (")", true), ("}}", false), ("x]", false)] {
    let (text, expected) = entry
    assert_eq(is_electric_input(text), expected, msg=text)
    assert_eq(ei.matches(text), expected, msg=text)
  }
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("  fn f() { #[a")
  while !stream.eol() {
    ignore(state.token(stream))
    stream.start = stream.pos
  }
  assert_eq(state.indent("", ""), None)
  let stream = @mode.StringStream::new("]")
  ignore(state.token(stream))
  assert_eq(state.copy().indent("", ""), Some(6))
  assert_eq(state.indent("}", "}"), Some(2))
}
