///|
test "copied TeX states share plugin counters and preserve their own stack" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("stex"),
  )
  let s = @mode.start_state(mode)
  ignore(s.token(@mode.StringStream::new("\\importmodule")))
  let branch = s.copy()
  ignore(branch.token(@mode.StringStream::new("[")))
  ignore(s.token(@mode.StringStream::new("{")))
  assert_eq(s.token(@mode.StringStream::new("x")), Some("builtin"))
  assert_eq(branch.token(@mode.StringStream::new("x")), Some("builtin"))
  ignore(branch.blank_line())
  assert_eq(branch.token(@mode.StringStream::new("x")), None)
  assert_eq(s.token(@mode.StringStream::new("x")), Some("builtin"))
}

///|
test "a delegated TeX command selects its plugin using the parent stream start" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("stex"),
  )
  let s = @mode.start_state(mode)
  let line = @mode.StringStream::new("xx\\ref{x}")
  line.pos = 2
  assert_eq(s.token(line), Some("tag"))
  line.start = line.pos
  assert_eq(s.token(line), Some("bracket"))
  line.start = line.pos
  assert_eq(s.token(line), None)
}
