///|
test "the standalone and editor packages share the vb tokenizer" {
  let state : @shared.State = @vb.State::new()
  let legacy : @vb.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
