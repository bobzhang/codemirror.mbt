///|
test "the standalone and editor packages share the velocity tokenizer" {
  let state : @shared.State = @velocity.State::new()
  let legacy : @velocity.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
