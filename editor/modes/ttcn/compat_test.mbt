///|
test "the standalone and editor packages share the ttcn tokenizer" {
  let state : @shared.State = @ttcn.State::new()
  let legacy : @ttcn.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
