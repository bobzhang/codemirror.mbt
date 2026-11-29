///|
test "Puppet raw editor callbacks retain both styles across a UTF-16 pair" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("puppet"))
  let state = @mode.start_state(m)
  let line = @mode.StringStream::new("𠮷f(")
  assert_eq(state.token(line), None)
  assert_eq(line.pos, 1)
  line.start = line.pos
  assert_eq(state.token(line), Some("def"))
  assert_eq(line.pos, 3)
}

///|
test "Puppet resource lookahead can rewind and switch to a replacement line" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("puppet"),
  )
  let state = @mode.start_state(mode)
  let original = @mode.StringStream::new("a{ x::x::x-")
  original.start = 3
  original.pos = 3
  assert_eq(state.token(original), None)
  original.start = 0
  original.pos = 0
  assert_eq(state.token(original), Some("def"))
  assert_eq(original.pos, 1)
  let replacement = @mode.StringStream::new("a{ x::x::x{")
  replacement.start = 3
  replacement.pos = 3
  assert_eq(state.token(replacement), Some("def"))
  assert_eq(replacement.pos, 10)
}
