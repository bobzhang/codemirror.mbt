///|
test "the editor package uses the standalone eiffel state" {
  let state : @shared.State = @eiffel.State::new()
  let old : @eiffel.State = state
  assert_eq(old.tokenize_line("class"), @shared.tokenize("class")[0])
}
