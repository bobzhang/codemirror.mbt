///|
test "embedded SAS comments use the parent start column and state copies are independent" {
  let mode = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("sas"))
  let state = @mode.start_state(mode)
  let s = @mode.StringStream::new("\t*x")
  s.pos = 1
  s.start = 0
  assert_eq(state.token(s), Some("operator"))
  s.start = 1
  s.pos = 1
  assert_eq(state.token(s), Some("comment"))
  assert_eq(s.pos, 3)
  assert_eq(state.token(@mode.StringStream::new("\"")), Some("string"))
  let copy = state.copy()
  assert_eq(copy.token(@mode.StringStream::new("end\"")), Some("string"))
  assert_eq(state.token(@mode.StringStream::new("next")), Some("string"))
  assert_eq(copy.token(@mode.StringStream::new("next")), None)
}

///|
test "delegated SAS callbacks preserve signed entry, parent rewind and code-unit styles" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("sas"))
  let s = @mode.start_state(m)
  let data = @mode.StringStream::new("data")
  data.pos = -1
  data.start = -1
  assert_eq(s.token(data), Some("builtin"))
  assert_eq(data.pos, 4)
  assert_eq(s.token(@mode.StringStream::new("demo;")), Some("variable-2"))
  let kw = @mode.StringStream::new("!then ")
  kw.pos = 1
  assert_eq(s.token(kw), Some("def"))
  assert_eq(kw.pos, 4)
  let fresh = @mode.start_state(m)
  let emoji = @mode.StringStream::new("😀&")
  assert_eq(fresh.token(emoji), None)
  assert_eq(emoji.pos, 1)
  emoji.start = 1
  assert_eq(fresh.token(emoji), Some("variable"))
  assert_eq(emoji.pos, 3)
}
