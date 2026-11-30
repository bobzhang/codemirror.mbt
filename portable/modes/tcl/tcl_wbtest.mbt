///|
test "MoonBit's raw virtual cursor continues through the start of a comment line" {
  let state = State::new()
  ignore(state.read_token("#*", 0, 0))
  assert_eq(state.read_token("*#", -1, -1), (2, Some("comment")))
  assert_eq(state.read_token("set", 0, 0), (3, Some("keyword")))
}
