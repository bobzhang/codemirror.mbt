///|
test "the ruby state and spans are shared across both import paths" {
  let state : @shared.State = @ruby.State::new()
  let old : @ruby.State = state
  assert_eq(old.tokenize_line("class"), @shared.tokenize("class")[0])
}
