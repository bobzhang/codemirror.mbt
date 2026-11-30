///|
test "both module paths use the same markdown state" {
  let state : @shared.State = @markdown.State::new()
  let legacy : @markdown.State = state
  let line = "**strong**"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
