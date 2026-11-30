///|
test "the standalone and editor packages share the sparql tokenizer" {
  let state : @shared.State = @sparql.State::new()
  let legacy : @sparql.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
