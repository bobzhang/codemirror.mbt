///|
test "the standalone and editor packages share the webidl tokenizer" {
  let state : @shared.State = @webidl.State::new()
  let legacy : @webidl.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
