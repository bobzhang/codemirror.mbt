///|
test "the standalone and editor packages share the yacas tokenizer" {
  let state : @shared.State = @yacas.State::new()
  let legacy : @yacas.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
