///|
test "the lua state and spans are shared across both import paths" {
  let state : @shared.State = @lua.State::new()
  let old : @lua.State = state
  assert_eq(old.tokenize_line("local"), @shared.tokenize("local")[0])
}
