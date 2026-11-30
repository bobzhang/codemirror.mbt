///|
test "the standalone and editor packages share the crystal tokenizer" {
  let state : @shared.State = @crystal.State::new()
  let legacy : @crystal.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
