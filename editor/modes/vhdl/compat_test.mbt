///|
test "the standalone and editor packages share the vhdl tokenizer" {
  let state : @shared.State = @vhdl.State::new()
  let legacy : @vhdl.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
