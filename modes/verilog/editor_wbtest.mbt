///|
test "embedded Verilog keeps signed regex offsets and independent starts" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("verilog"),
  )
  for
    (line, pos, start, end, k) in [
      ("xxx12", -2, -2, 0, Some("number")),
      ("xmodule", 2, 1, 7, Some("keyword")),
      ("😀m", 1, 1, 2, None),
      ("x", 8, 1, 8, None),
    ] {
    let st = (m.start_state)(0)
    let stream = @mode.StringStream::new(line)
    stream.pos = pos
    stream.start = start
    assert_eq(st.token(stream), k)
    assert_eq(stream.pos, end)
  }
}

///|
test "an embedded TL-Verilog line can start beyond the indentation column" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-tlv"),
  )
  let st = (mode.start_state)(0)
  let s = @mode.StringStream::new("xxxxxxrest")
  s.pos = 6
  s.start = 6
  s.line_start = 6
  assert_eq(st.token(s), Some("number"))
  assert_eq(s.pos, 10)
}
