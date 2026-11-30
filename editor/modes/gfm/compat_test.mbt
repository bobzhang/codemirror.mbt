///|
test "both module paths use the same gfm state" {
  let state : @shared.State = @gfm.State::new()
  let legacy : @gfm.State = state
  let line = "**take** issue #123"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
