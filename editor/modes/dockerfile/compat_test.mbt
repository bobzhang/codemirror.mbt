///|
test "the standalone and editor packages share the dockerfile tokenizer" {
  let state : @shared.State = @dockerfile.State::new()
  let legacy : @dockerfile.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
