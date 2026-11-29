///|
test "the editor uses raw UTF-16 starts for reserved words and continued delimiters" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("elm"))
  for
    (text, start, pos, end, style) in [
      ("xcase", 1, 3, 5, "keyword"),
      ("while", 0, 9, 9, "error"),
      ("case", 0, 9, 9, "keyword"),
      ("😀as", 1, 1, 2, "error"),
      ("x", 0, -3, -2, "error"),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(text)
    s.start = start
    s.pos = pos
    assert_eq(st.token(s), Some(style))
    assert_eq(s.pos, end)
  }
  for
    (open, close, end) in [("[glsl|", "😀|]", 4), ("\"\"\"", "😀\"\"\"", 5)] {
    let st = (m.start_state)(0)
    ignore(st.token(@mode.StringStream::new(open)))
    let s = @mode.StringStream::new(close)
    s.pos = 1
    s.start = 1
    assert_eq(st.token(s), Some("string"))
    assert_eq(s.pos, end)
  }
}
