///|
test "copies preserve APL arity and delegated raw cursors retain single-unit behavior" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("apl"))
  let state = @mode.start_state(m)
  let s = @mode.StringStream::new("abc")
  s.pos = -1
  assert_eq(state.token(s), Some("keyword"))
  assert_eq(s.pos, 3)
  let copy = state.copy()
  ignore(copy.token(@mode.StringStream::new("(")))
  assert_eq(state.token(@mode.StringStream::new("+")), Some("function apl-add"))
  assert_eq(
    copy.token(@mode.StringStream::new("+")),
    Some("function apl-conjugate"),
  )
}
