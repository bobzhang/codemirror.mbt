///|
test "copied pending captures are detached from text and retain editor offsets" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("dockerfile"),
  )
  let s = @mode.start_state(mode)
  let input = @mode.StringStream::new("RUN [")
  assert_eq(s.token(input), None)
  assert_eq(input.pos, 0)
  assert_eq(s.get("state"), Json::string("array"))
  let copy = s.copy()
  let replacement = @mode.StringStream::new("x")
  assert_eq(copy.token(replacement), Some("keyword"))
  assert_eq(replacement.pos, 3)
  assert_eq(s.token(input), Some("keyword"))
  assert_eq(input.pos, 3)
  let fallback = @mode.StringStream::new("")
  let fresh = @mode.start_state(mode)
  assert_eq(fresh.token(fallback), None)
  assert_eq(fallback.pos, 0)
}
