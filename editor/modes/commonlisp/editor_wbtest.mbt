///|
test "raw regex matches use signed UTF-16 slices independently from current()" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("commonlisp"),
  )
  for
    (line, pos, start, end, k) in [
      ("x123", -3, -3, 0, "number"),
      ("xnil", 2, 1, 4, "atom"),
      ("😀x", 1, 1, 3, "variable"),
      ("nil", 8, 0, 8, "atom"),
      ("yy#x-ff", 2, 2, 7, "number"),
    ] {
    let st = (m.start_state)(0)
    let s = @mode.StringStream::new(line)
    s.pos = pos
    s.start = start
    assert_eq((st.token(s), s.pos), (Some(k), end))
  }
}
