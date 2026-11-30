///|
test "both module paths use the same haml state" {
  let state : @shared.State = @haml.State::new()
  let legacy : @haml.State = state
  let line = "%p= x"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
