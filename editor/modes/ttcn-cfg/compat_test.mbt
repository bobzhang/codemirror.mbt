///|
test "the standalone and editor packages share the ttcn-cfg tokenizer" {
  let state : @shared.State = @ttcn_cfg.State::new()
  let legacy : @ttcn_cfg.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}
