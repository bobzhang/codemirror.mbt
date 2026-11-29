///|
test "raw cursor, word start and pending triple quotes use UTF-16 units" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("groovy"))
  for
    (line, start, pos, end, style) in [
      ("xclass", 1, 3, 6, "keyword"),
      ("class", 0, 9, 9, "keyword"),
      ("x", 0, -3, -2, "variable"),
      ("😀class", 0, 0, 1, "variable"),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = start
    assert_eq(st.token(s), Some(style))
    assert_eq(s.pos, end)
  }
}
