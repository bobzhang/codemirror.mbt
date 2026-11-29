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
