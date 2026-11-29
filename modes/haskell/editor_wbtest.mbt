///|
test "editor starts, dictionary overrides and code-unit reads" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("haskell"),
  )
  for
    (line, start, pos, end, style) in [
      ("data", 0, 2, 4, Some("keyword")),
      ("data", 1, 2, 4, Some("variable")),
      ("x", 0, -1, 0, Some("error")),
      ("x", 0, 3, 3, Some("variable")),
      ("'😀'", 0, 0, 2, Some("string error")),
      ("😀abc", 1, 1, 2, Some("error")),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
}
