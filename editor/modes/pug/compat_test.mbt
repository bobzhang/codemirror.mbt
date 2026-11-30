///|
test "both module paths use the same pug state" {
  let state : @shared.State = @pug.State::new()
  let legacy : @pug.State = state
  let line = "div(a=left + right b=done)"
  assert_eq(legacy.tokenize_line(line), @shared.tokenize(line)[0])
}
