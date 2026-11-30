///|
test "the editor package uses the standalone fortran state" {
  let state : @shared.State = @fortran.State::new()
  let old : @fortran.State = state
  assert_eq(old.tokenize_line("INTEGER"), @shared.tokenize("INTEGER")[0])
}
