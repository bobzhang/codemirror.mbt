///|
test "Tiki headers use the embedded line start and open block copies can diverge" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("tiki"),
  )
  let s = @mode.start_state(mode)
  let line = @mode.StringStream::new("ab!heading")
  line.pos = 2
  line.line_start = 2
  assert_eq(s.token(line), Some("header string"))
  assert_eq(line.pos, 10)
  ignore(s.token(@mode.StringStream::new("~np~opened")))
  let branch = s.copy()
  assert_eq(branch.token(@mode.StringStream::new("x~/np~")), Some("meta"))
  assert_eq(
    branch.token(@mode.StringStream::new("!heading")),
    Some("header string"),
  )
  assert_eq(s.token(@mode.StringStream::new("!heading")), Some("meta"))
}
