///|
test "Stylus preserves copied string state and a raw code-unit cursor" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-styl"),
  )
  let st = @mode.start_state(m)
  let open = @mode.StringStream::new("'text\\")
  assert_eq(st.token(open), Some("string"))
  let branch = st.copy()
  assert_eq(branch.token(@mode.StringStream::new("end'")), Some("string"))
  assert_eq(st.token(@mode.StringStream::new("different'")), Some("string"))
  let raw = @mode.StringStream::new("😀foo")
  raw.pos = 1
  raw.start = 1
  ignore(st.token(raw))
  assert_eq(raw.pos, 2)
}
