///|
test "embedded tokens use the outer raw start, signed cursor and code-unit widths" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("mirc"))
  for
    (line, start, pos, end, style) in [
      ("set", 0, -1, 3, Some("keyword")),
      ("set", 0, -2, -1, None),
      ("!ECHO", 1, 3, 5, Some("keyword")),
      ("$ABS", 0, 5, 5, None),
      ("xset", 1, 8, 8, Some("keyword")),
      ("\\😀set", 0, 0, 2, Some("number")),
      ("😀set", 1, 1, 5, None),
    ] {
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    let st = (m.start_state)(0)
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}
