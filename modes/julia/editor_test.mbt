///|
test "editor token callbacks retain raw halves inside a supplementary identifier" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("julia"))
  let state = @mode.start_state(m)
  let s = @mode.StringStream::new("😀∘x")
  s.pos = 1
  s.start = 1
  assert_eq(state.token(s), Some("variable"))
  assert_eq(s.pos, 2)
  let copy = state.copy()
  s.start = s.pos
  assert_eq(copy.token(s), Some("operator"))
  assert_eq(s.pos, 3)
}

///|
test "Julia numeric suffixes use the signed cursor resulting from each rule" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("julia"),
  )
  for (text, pos, end) in [("im 1", -1, 2), ("0x1", -3, 1)] {
    let state = @mode.start_state(mode)
    let stream = @mode.StringStream::new(text)
    stream.start = pos
    stream.pos = pos
    assert_eq(state.token(stream), Some("number"))
    assert_eq(stream.pos, end)
  }
}
