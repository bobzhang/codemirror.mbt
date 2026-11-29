///|
test "embedded streams preserve split scalar, signed regex and past-end cursors" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/coffeescript"),
  )
  for
    (line, start, pos, end, style) in [
      ("😀a", 0, 0, 1, Some("error")),
      ("😀a", 1, 1, 2, Some("error")),
      ("xif", 0, -2, 0, Some("keyword")),
      ("///", -1, 0, 3, Some("operator")),
      ("xor=", 0, -3, 0, Some("operator")),
      ("xand=", 0, -4, 0, Some("operator")),
      ("x", 0, 3, 3, Some("error")),
      ("xx@property", 0, 2, 11, Some("property")),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = start
    assert_eq(st.token(s), style)
    assert_eq(s.pos, end)
  }
  let st = (m.start_state)(0)
  ignore(st.token(@mode.StringStream::new("###open")))
  let s = @mode.StringStream::new("a###z")
  s.pos = -4
  assert_eq(st.token(s), Some("comment"))
  assert_eq(s.pos, -1)
}
