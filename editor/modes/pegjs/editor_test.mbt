///|
test "importing the PEG editor also registers its JavaScript action mode" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("pegjs"))
  let state = @mode.start_state(m)
  let stream = @mode.StringStream::new("{return 1}")
  ignore(state.token(stream))
  stream.start = stream.pos
  assert_eq(state.token(stream), Some("keyword"))
}

///|
test "editor PEG character class returns a zero-width transition before its bracket" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("pegjs"))
  let state = @mode.start_state(m)
  let stream = @mode.StringStream::new("[]")
  assert_eq(state.token(stream), Some("bracket"))
  stream.start = stream.pos
  assert_eq(state.token(stream), None)
  assert_eq(stream.pos, 1)
  assert_eq(state.token(stream), Some("bracket"))
  assert_eq(stream.pos, 2)
}

///|
test "PEG grammar copies maintain independent outer literal state" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("pegjs"))
  let state = @mode.start_state(m)
  ignore(state.token(@mode.StringStream::new("/*")))
  let copy = state.copy()
  assert_eq(copy.token(@mode.StringStream::new("*/")), Some("comment"))
  assert_eq(copy.token(@mode.StringStream::new("rule")), Some("variable-2"))
  assert_eq(state.token(@mode.StringStream::new("rule")), Some("comment"))
}
