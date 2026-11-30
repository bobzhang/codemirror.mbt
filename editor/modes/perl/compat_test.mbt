///|
test "the standalone and editor packages share the perl tokenizer" {
  let state : @shared.State = @perl.State::new()
  let legacy : @perl.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
