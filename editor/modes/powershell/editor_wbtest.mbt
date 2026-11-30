///|
test "repeated raw calls before the physical line reuse only the current literal" {
  let state = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("powershell")),
  )
  for
    (text, width, style) in [
      ("a" + "-".repeat(16), 1, "identifier"),
      ("if" + " ".repeat(15), 2, "keyword"),
      ("-v" + "x".repeat(15), 1, "operator"),
      ("a" + "-".repeat(8000), 1, "identifier"),
    ] {
    let stream = @mode.StringStream::new(text)
    stream.pos = -3 * text.length()
    while stream.pos < -text.length() {
      stream.start = stream.pos
      assert_eq(state.token(stream), Some(style))
      assert_eq(stream.pos, stream.start + width)
    }
  }
}
