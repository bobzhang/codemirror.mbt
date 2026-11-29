///|
test "a long unrecognized property group and flat scopes keep bounded state" {
  let st = State::new(indent_unit=0)
  ignore(st.tokenize_line("x".repeat(65536) + ":"))
  assert_true(st.prev_prop is None)
  for _ in 0..<1024 {
    ignore(st.tokenize_line(".panel"))
    ignore(st.tokenize_line("  --x: 1"))
  }
  assert_eq(st.scopes, [0])
  ignore(st.tokenize_line("border-top:"))
  assert_eq(st.prev_prop, Some("border-top"))
  assert_eq(st.tokenize_line("  color: red")[2].style, Some("property"))
}

///|
test "negative standalone indentation units are flat" {
  let st = State::new(indent_unit=-1)
  for _ in 0..<4096 {
    ignore(st.tokenize_line(".panel"))
  }
  assert_eq(st.scopes, [0])
}
