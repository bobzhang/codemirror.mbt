///|
test "copied Rust definitions replay independent relative capture lengths" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("rust"),
  )
  let s = @mode.start_state(mode)
  let input = @mode.StringStream::new("let name")
  assert_eq(s.token(input), Some("keyword"))
  let copy = s.copy()
  let alternate = @mode.StringStream::new("x")
  alternate.pos = 1
  assert_eq(copy.token(alternate), None)
  assert_eq(alternate.pos, 2)
  assert_eq(copy.token(alternate), Some("def"))
  assert_eq(alternate.pos, 6)
  assert_eq(s.token(input), None)
  assert_eq(input.pos, 4)
}
