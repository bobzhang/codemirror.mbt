///|
test "Smarty base sees text only up to an upcoming delimiter and copied comments close independently" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("smarty"))
  let s = @mode.start_state(m)
  let stream = @mode.StringStream::new("txt{*open")
  assert_eq(s.token(stream), None)
  assert_eq(stream.pos, 3)
  assert_eq(stream.string, "txt{*open")
  stream.start = 3
  assert_eq(s.token(stream), Some("comment"))
  let branch = s.copy()
  assert_eq(branch.token(@mode.StringStream::new("*}")), Some("comment"))
  assert_eq(branch.token(@mode.StringStream::new("plain")), None)
  assert_eq(s.token(@mode.StringStream::new("plain")), Some("comment"))
}
