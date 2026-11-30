///|
test "the standalone and editor packages share the coffeescript tokenizer" {
  let state : @shared.State = @coffeescript.State::new()
  let legacy : @coffeescript.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
