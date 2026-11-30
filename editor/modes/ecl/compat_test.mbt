///|
test "the editor package uses the standalone ecl state" {
  let state : @shared.State = @ecl.State::new()
  let old : @ecl.State = state
  assert_eq(old.tokenize_line("IF"), @shared.tokenize("IF")[0])
}
