///|
test "delegated Cypher tokens use the parent token start and preserve UTF-16 editor callbacks" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("cypher"))
  let state = @mode.start_state(m)
  let stream = @mode.StringStream::new("MATCH")
  stream.pos = 4
  assert_eq(state.token(stream), Some("keyword"))
  assert_eq(stream.pos, 5)
  stream.pos = -1
  assert_eq(state.token(stream), Some("keyword"))
  assert_eq(stream.pos, 5)
  let emoji = @mode.StringStream::new("😀")
  assert_eq(state.token(emoji), Some("variable"))
  assert_eq(emoji.pos, 1)
}

///|
test "a parent token starting inside a surrogate pair cannot equal an ASCII word" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("cypher"))
  let state = @mode.start_state(m)
  let stream = @mode.StringStream::new("😀MATCH")
  stream.start = 1
  stream.pos = 2
  assert_eq(state.token(stream), Some("variable"))
  assert_eq(stream.pos, 7)
}
