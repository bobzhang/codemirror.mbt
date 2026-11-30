///|
test "the standalone and editor packages share the turtle tokenizer" {
  let state : @shared.State = @turtle.State::new()
  let legacy : @turtle.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
