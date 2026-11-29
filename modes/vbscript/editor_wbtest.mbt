///|
test "raw signed numeric and independent cursor boundaries" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("vbscript"),
  )
  for
    (text, pos, start, end, k) in [
      ("xxx12", -2, -2, 0, "number"),
      ("x", 6, 1, 6, "error"),
      ("😀", 1, 1, 2, "error"),
      ("x.end", 2, 1, 5, "keyword"),
    ] {
    let st = (mode.start_state)(0)
    let s = @mode.StringStream::new(text)
    s.pos = pos
    s.start = start
    assert_eq(st.token(s), Some(k))
    assert_eq(s.pos, end)
  }
}

///|
test "overlapping numeric candidates and a changed visible boundary" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("vbscript"),
  )
  let st = (m.start_state)(0)
  let raw = "12.".repeat(8192)
  let stream = @mode.StringStream::new(raw + "x".repeat(32768))
  while stream.pos < raw.length() - 10 {
    stream.start = stream.pos
    assert_eq(st.token(stream), Some("error"))
  }
  stream.start = stream.pos
  stream.string = raw + " " + "x".repeat(32767)
  assert_eq(st.token(stream), Some("number"))
}

///|
test "the typed editor configuration selects the same ASP vocabulary as standalone" {
  for (flag, style) in [(true, "variable-2"), (false, "variable")] {
    let mode = @mode.get_mode(
      @mode.ModeConfig::new(extra=Map([("isASP", Json::boolean(flag))])),
      @mode.ModeSpec::new("vbscript"),
    )
    let sample = "Response"
    assert_eq(
      (mode.start_state)(0).token(@mode.StringStream::new(sample)),
      Some(style),
    )
    assert_eq(
      State::new(is_asp=flag).tokenize_line(sample)[0].style,
      Some(style),
    )
  }
}
