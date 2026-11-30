///|
test "custom TTCN keyword precedence and parent token start" {
  let spec = @mode.ModeSpec::new("ttcn", options={
    "keywords": Json::object({
      "both": Json::boolean(false),
      "prefixword": Json::boolean(true),
    }),
    "types": Json::object({ "both": Json::boolean(true) }),
  })
  let m = @mode.get_mode(@mode.ModeConfig::new(), spec)
  let s = @mode.start_state(m)
  assert_eq(s.token(@mode.StringStream::new("both")), Some("keyword"))
  let stream = @mode.StringStream::new("prefixword")
  stream.pos = 6
  assert_eq(s.token(stream), Some("keyword"))
  assert_eq(stream.pos, 10)
  ignore(s.token(@mode.StringStream::new("\"unterminated")))
  assert_eq(s.token(@mode.StringStream::new("both")), Some("keyword"))
  ignore(s.token(@mode.StringStream::new("/*")))
  let copy = s.copy()
  assert_eq(copy.token(@mode.StringStream::new("*/")), Some("comment"))
  assert_eq(copy.token(@mode.StringStream::new("both")), Some("keyword"))
  assert_eq(s.token(@mode.StringStream::new("both")), Some("comment"))
}
