///|
test "the editor package uses the standalone haskell state" {
  let state : @shared.State = @haskell.State::new()
  let old : @haskell.State = state
  assert_eq(old.tokenize_line("data"), @shared.tokenize("data")[0])
}
