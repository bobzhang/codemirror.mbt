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

///|
test "Smarty restores stream text only when it imposed a delimiter boundary" {
  @mode.define_mode("smarty-short-base", (_, _) => {
    @mode.Mode::stateless("smarty-short-base", stream => {
      stream.string = "a"
      stream.skip_to_end()
      None
    })
  })
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("smarty", options={
      "baseMode": Json::string("smarty-short-base"),
    }),
  )
  let s = @mode.start_state(m)
  let plain = @mode.StringStream::new("abc")
  assert_eq(s.token(plain), None)
  assert_eq(plain.pos, 1)
  assert_eq(plain.string, "a")
  let delimited = @mode.StringStream::new("abc{$x}")
  assert_eq(s.token(delimited), None)
  assert_eq(delimited.pos, 1)
  assert_eq(delimited.string, "abc{$x}")
}
