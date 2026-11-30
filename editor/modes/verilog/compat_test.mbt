///|
test "the standalone and editor packages share the verilog tokenizer" {
  let state : @shared.State = @verilog.State::new()
  let legacy : @verilog.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
