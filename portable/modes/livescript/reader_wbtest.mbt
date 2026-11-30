///|
test "raw regexp lookahead is released at the end of changed input" {
  let state = State::new()
  let reader = TokenReader::new()
  for size in [64, 4096] {
    let prefix = "/[ /" + "[a]".repeat(size)
    assert_eq(
      reader.read_token(state, prefix + "[", 0, 0).1,
      "keyword operator",
    )
    let changed = prefix + "/"
    assert_eq(
      reader.read_token(state, changed, 3, 3),
      (changed.length(), "string regex"),
    )
    assert_true(reader.range is None)
  }
}
