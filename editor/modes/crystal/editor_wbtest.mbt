///|
test "Crystal editor keeps raw code units, cursor starts and state-only handoffs" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("crystal"),
  )
  for
    (line, start, pos, end, k) in [
      ("xif", 1, 2, 3, Some("keyword")),
      ("x", 0, 9, 9, None),
      ("abcd", -2, -3, 0, Some("variable")),
      ("😀if", 1, 1, 4, Some("variable")),
      ("x(", 0, -1, 0, None),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.start = start
    s.pos = pos
    assert_eq(st.token(s), k)
    assert_eq(s.pos, end)
  }
  let st = (m.start_state)(0)
  let s = @mode.StringStream::new("class !")
  ignore(st.token(s))
  s.start = s.pos
  ignore(st.token(s))
  s.start = s.pos
  assert_eq(st.token(s), Some("def"))
  assert_eq(s.pos, 6)
  assert_eq(st.token(s), Some("operator"))
  assert_eq(s.pos, 7)
}
