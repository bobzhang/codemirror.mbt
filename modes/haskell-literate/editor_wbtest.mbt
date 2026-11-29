///|
test "embedded line starts recognize exactly one marker, including after hidden text" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-literate-haskell"),
  )
  let st = (m.start_state)(0)
  let s = @mode.StringStream::new("xx>where")
  s.line_start = 2
  s.pos = 2
  s.start = 2
  assert_eq(st.token(s), Some("meta"))
  assert_eq(s.pos, 3)
  s.start = s.pos
  assert_eq(st.token(s), Some("keyword"))
  assert_eq(s.pos, 8)
  assert_true(st.inner_mode() is Some(_))
  let p = @mode.StringStream::new("prose")
  assert_eq(st.token(p), Some("comment"))
  assert_eq(p.pos, 5)
  assert_eq(st.inner_mode() is None, true)
  p.pos = 10
  assert_eq(st.token(p), Some("comment"))
  assert_eq(p.pos, 5)
  p.line_start = -2
  p.pos = -2
  assert_eq(st.token(p), Some("comment"))
  assert_eq(p.pos, 5)
}
