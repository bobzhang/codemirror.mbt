///|
test "both module paths use the same vue state" {
  let state : @shared.State = @vue.State::new()
  let legacy : @vue.State = state
  let line = "<template>{{message}}</template>"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
