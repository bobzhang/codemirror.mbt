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
