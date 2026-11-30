///|
test "raw mode token follows StringStream.match at a negative cursor" {
  let state = State::new()
  assert_eq(state.read_code_unit("dup", -3), (0, Some("builtin")))
  assert_eq(state.read_code_unit("x  ", -2), (-2, None))
  assert_eq(state.read_code_unit("prefix S\" x\"", -5), (-2, Some("string")))
  assert_eq(state.read_code_unit("   \\ text", -6), (9, Some("comment")))
}
