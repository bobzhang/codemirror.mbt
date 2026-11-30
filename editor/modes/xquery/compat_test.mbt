///|
test "the standalone and editor packages share the xquery tokenizer" {
  let state : @shared.State = @xquery.State::new()
  let legacy : @xquery.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
