///|
test "the standalone and editor packages share the wast tokenizer" {
  let state : @shared.State = @wast.State::new()
  let legacy : @wast.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
