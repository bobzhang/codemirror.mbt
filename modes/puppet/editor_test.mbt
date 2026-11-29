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
