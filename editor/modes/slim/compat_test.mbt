///|
test "both module paths use the same slim state" {
  let state : @shared.State = @slim.State::new()
  let legacy : @slim.State = state
  let line = "div class=\"x\""
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
