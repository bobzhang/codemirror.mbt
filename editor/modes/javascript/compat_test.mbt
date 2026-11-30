///|
test "the javascript state and spans are shared across both import paths" {
  let dialect : @shared.Dialect = @javascript.Dialect::TypeScript
  assert_true(dialect is @javascript.Dialect::TypeScript)
  let state : @shared.State = @javascript.State::new(dialect~)
  let old : @javascript.State = state
  assert_eq(
    old.tokenize_line("const a: string = ''"),
    @shared.tokenize("const a: string = ''", dialect~)[0],
  )
}
