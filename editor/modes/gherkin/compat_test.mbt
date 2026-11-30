///|
test "the editor package uses the standalone gherkin state" {
  let state : @shared.State = @gherkin.State::new()
  let old : @gherkin.State = state
  assert_eq(old.tokenize_line("Feature:"), @shared.tokenize("Feature:")[0])
}
