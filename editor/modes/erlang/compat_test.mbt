///|
test "the editor package uses the standalone erlang state" {
  let state : @shared.State = @erlang.State::new()
  let old : @erlang.State = state
  assert_eq(old.tokenize_line("foo(x)"), @shared.tokenize("foo(x)")[0])
}
