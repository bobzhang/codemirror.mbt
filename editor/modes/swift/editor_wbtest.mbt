///|
test "raw signed regex starts, marker text and split surrogate callbacks" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("swift"))
  for
    (line, start, pos, end, style) in [
      ("xlet", 1, -3, 0, Some("variable")),
      ("x123", 0, -3, 0, Some("number")),
      ("😀x", 0, 0, 1, None),
      ("abc", 0, 9, 9, None),
      ("xlet", 1, 2, 4, Some("keyword")),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}
