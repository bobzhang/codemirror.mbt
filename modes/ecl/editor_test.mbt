///|
test "nested ECL uses the parent token prefix for data types" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("ecl"))
  let state = @mode.start_state(m)
  let stream = @mode.StringStream::new("STRING12")
  stream.pos = 4
  assert_eq(state.token(stream), Some("variable-3"))
  assert_eq(stream.pos, 8)
  let copy = state.copy()
  ignore(copy.token(@mode.StringStream::new("/*")))
  assert_eq(state.token(@mode.StringStream::new("if")), Some("keyword"))
}

///|
test "raw ECL callbacks accept a truncated line and keep UTF-16 cursor positions" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("ecl"))
  let s = @mode.start_state(m)
  let stream = @mode.StringStream::new("IF")
  stream.pos = -1
  assert_eq(s.token(stream), Some("keyword"))
  assert_eq(stream.pos, 2)
  let emoji = @mode.StringStream::new("😀IF")
  assert_eq(s.token(emoji), None)
  assert_eq(emoji.pos, 1)
  emoji.start = 1
  assert_eq(s.token(emoji), None)
  assert_eq(emoji.pos, 4)
  ignore(s.token(@mode.StringStream::new("/*")))
  let outside = @mode.StringStream::new("x")
  outside.pos = 2147483647
  assert_eq(s.token(outside), Some("comment"))
  assert_eq(outside.pos, 2147483647)
}
