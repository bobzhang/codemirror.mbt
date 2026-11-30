///|
test "both module paths use the same php state" {
  let state : @shared.State = @php.State::new()
  let legacy : @php.State = state
  let line = "<b><?php echo 1 ?></b>"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
