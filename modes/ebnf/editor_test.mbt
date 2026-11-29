///|
test "character classes retain their state after consuming a negatively offset stream" {
  let s = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("ebnf")),
  )
  assert_eq(s.token(@mode.StringStream::new("[")), Some("bracket"))
  let stream = @mode.StringStream::new("ab")
  stream.pos = -1
  assert_eq(s.token(stream), Some("operator"))
  assert_eq(stream.pos, 2)
  let next = @mode.StringStream::new("c]")
  assert_eq(s.token(next), Some("operator"))
  assert_eq(next.pos, 1)
}
