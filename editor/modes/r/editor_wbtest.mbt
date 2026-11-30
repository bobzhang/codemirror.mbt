///|
test "editor lookups use the raw signed token start and copy context" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=3),
    @mode.ModeSpec::new("r"),
  )
  for
    (line, start, pos, end, style) in [
      ("xNA", 1, 2, 3, Some("atom")),
      ("return", 0, 2, 6, Some("builtin")),
      ("xif", 0, 1, 3, Some("variable")),
      ("if", 0, -1, 0, None),
      ("x", 0, 8, 8, None),
      ("😀", 0, 0, 1, None),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = start
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}

///|
test "R indentation uses the configured root and the opening token's column" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=3),
    @mode.ModeSpec::new("r"),
  )
  let state = (mode.start_state)(0)
  assert_eq(state.indent("x", "x"), Some(0))
  let stream = @mode.StringStream::new("\tfoo(x,", tab_size=4)
  while !stream.eol() {
    stream.start = stream.pos
    ignore(state.token(stream))
  }
  assert_eq(state.indent("x", "x"), Some(8))
  assert_eq(state.indent(")", ")"), Some(7))
}
