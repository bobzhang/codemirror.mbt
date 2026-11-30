///|
test "the standalone and editor packages share the vbscript tokenizer" {
  let state : @shared.State = @vbscript.State::new()
  let legacy : @vbscript.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
