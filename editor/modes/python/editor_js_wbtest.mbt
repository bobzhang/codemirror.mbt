///|
test "custom patterns match positive lengths at the token cursor" {
  let global = @js.RegExp::new("%%", flags="g")
  global.set_last_index(2)
  let matcher = regexp_matcher(global)
  assert_eq(matcher("a %%", 0), None)
  assert_eq(matcher("a %%", 2), Some(2))
  assert_eq(global.last_index(), 2)
  let m = python_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("python", options={ "identifiers": "^[a-z]*" }),
  )
  let st = (m.start_state)(0)
  let s = @mode.StringStream::new("?")
  assert_eq(st.token(s), Some("error"))
  assert_eq(s.pos, 1)
}

///|
test "a custom single-code-unit identifier stays in the editor while portable spans cover the scalar" {
  let m = python_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("python", options={ "identifiers": "^." }),
  )
  let state = @mode.start_state(m)
  let line = @mode.StringStream::new("😀")
  assert_eq(state.token(line), Some("variable"))
  assert_eq(line.pos, 1)
  line.start = line.pos
  assert_eq(state.token(line), Some("variable"))
  assert_eq(line.pos, 2)
}
