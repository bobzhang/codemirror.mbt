///|
test "the sql state and spans are shared across both import paths" {
  let dialect : @shared.Dialect = @sql.Dialect::PostgreSql
  assert_true(dialect is @sql.Dialect::PostgreSql)
  let state : @shared.State = @sql.State::new(dialect~)
  let old : @sql.State = state
  assert_eq(
    old.tokenize_line("SELECT 1"),
    @shared.tokenize("SELECT 1", dialect~)[0],
  )
}
