///|
test "both module paths use the same django state" {
  let state : @shared.State = @django.State::new()
  let legacy : @django.State = state
  let line = "<p>{{ name|lower }}</p>"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
