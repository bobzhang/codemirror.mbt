///|
test "the COBOL editor observes the parent token start when classifying modified text" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("cobol"))
  let s = @mode.start_state(m)
  let stream = @mode.StringStream::new("       MOVe")
  stream.start = 7
  stream.pos = 10
  assert_eq(s.token(stream), Some("keyword"))
  assert_eq(stream.pos, 11)
  let emoji = @mode.StringStream::new("😀")
  assert_eq(s.token(emoji), Some("def"))
  assert_eq(emoji.pos, 1)
}

///|
test "rewinding an embedded COBOL cursor scans an open string to its quote" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("cobol"))
  let state = @mode.start_state(m)
  let open = @mode.StringStream::new("       '")
  open.start = 7
  open.pos = 7
  assert_eq(state.token(open), Some("string"))
  let next = @mode.StringStream::new("x' abc")
  next.start = -2
  next.pos = -2
  assert_eq(state.token(next), Some("string"))
  assert_eq(next.pos, 2)
}

///|
test "a wide embedded token past column 79 cannot consume its next symbol" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("cobol"))
  let s = @mode.start_state(m)
  let stream = @mode.StringStream::new("!".repeat(65_536) + "MOVE")
  stream.start = 80
  stream.pos = 65_535
  assert_eq(s.token(stream), None)
  assert_eq(stream.pos, 65_536)
}
