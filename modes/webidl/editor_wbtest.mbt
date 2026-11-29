///|
test "signed matches and embedded raw token text retain their separate positions" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("webidl"))
  let st = (m.start_state)(0)
  for
    (line, start, pos, end, style) in [
      ("prefixinterface", 0, 6, 15, Some("keyword")),
      ("next", 0, 0, 4, Some("variable")),
      ("xinterface", 1, 1, 10, Some("keyword")),
      ("next", 0, 0, 4, Some("def")),
      ("xlong", 0, -4, 0, Some("variable-3")),
      ("//", 0, -2, -1, None),
      ("/*", 0, -2, 0, Some("comment")),
      ("x", 0, 9, 1, Some("comment")),
      ("*/", 0, 0, 2, Some("comment")),
      ("𠮷.5", 0, 1, 2, None),
      ("x", 0, 5, 5, None),
    ] {
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = start
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}
