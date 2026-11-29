///|
test "base-mode requests carry raw stream starts and signed offsets" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("rst-base"),
  )
  for
    (line, pos, start, origin, end, style) in [
      ("xx====", 2, 2, 2, 6, Some("header")),
      ("xx====", -4, 0, -4, 0, Some("header")),
      ("😀a", 1, 1, 0, 2, None),
      ("end", 8, 0, 0, 8, None),
      ("xx.. math::", 2, 1, 2, 5, Some("meta")),
    ] {
    let st = (m.start_state)(0)
    let stream = @mode.StringStream::new(line)
    stream.pos = pos
    stream.start = start
    stream.line_start = origin
    assert_eq(st.token(stream), style)
    assert_eq(stream.pos, end)
  }
}

///|
test "a failed reference boundary is verified after an editor changes the line" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("rst-base"),
  )
  let st = (mode.start_state)(0)
  let s = @mode.StringStream::new("abcdef plain")
  assert_eq(st.token(s), None)
  s.start = s.pos
  s.string = "abcdef_ "
  assert_eq(st.token(s), Some("link"))
  assert_eq(s.pos, 7)
  s.string = "ab plain"
  s.start = 0
  s.pos = 0
  assert_eq(st.token(s), None)
  s.string = "abc_"
  s.start = s.pos
  assert_eq(st.token(s), Some("link"))
  assert_eq(s.pos, 4)
}

///|
test "long cached names are rechecked on same-length stream replacement" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("rst-base"),
  )
  let st = (m.start_state)(0)
  let old = "a".repeat(96)
  let s = @mode.StringStream::new(old)
  assert_eq(st.token(s), None)
  s.start = s.pos
  s.string = old[:95].to_owned() + "_"
  assert_eq(st.token(s), Some("link"))
  assert_eq(s.pos, 96)
}
