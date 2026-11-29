///|
test "raw Octave callbacks keep an embedded UTF-16 cursor on its original unit" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("octave"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("😀'x")
  stream.start = 1
  stream.pos = 1
  assert_eq(state.token(stream), Some("variable"))
  assert_eq(stream.pos, 2)
  assert_eq(state.token(stream), Some("operator"))
  assert_eq(stream.pos, 3)
}

///|
test "a rewound editor can open a multiline Octave comment at the end of a line" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("octave"),
  )
  let state = @mode.start_state(mode)
  let open = @mode.StringStream::new("x%{")
  open.start = -2
  open.pos = -2
  assert_eq(state.token(open), Some("comment"))
  assert_eq(open.pos, 3)
  let next = @mode.StringStream::new("x")
  assert_eq(state.token(next), Some("comment"))
  assert_eq(next.pos, 1)
}
