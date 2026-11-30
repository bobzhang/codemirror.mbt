///|
test "both module paths use the same jsx state" {
  let state : @shared.State = @jsx.State::new()
  let legacy : @jsx.State = state
  let line = "const x = <A n={1}>{name}</A>"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
