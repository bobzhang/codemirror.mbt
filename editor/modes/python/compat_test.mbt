///|
test "the python state and spans are shared across both import paths" {
  let dialect : @shared.Dialect = @python.Dialect::Cython
  assert_true(dialect is @python.Dialect::Cython)
  let state : @shared.State = @python.State::new(dialect~)
  let old : @python.State = state
  assert_eq(
    old.tokenize_line("async def f():"),
    @shared.tokenize("async def f():", dialect~)[0],
  )
}
