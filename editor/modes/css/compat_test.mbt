///|
test "the css state and spans are shared across both import paths" {
  let dialect : @shared.Dialect = @css.Dialect::Scss
  assert_true(dialect is @css.Dialect::Scss)
  let keyword : @shared.KeywordGroup = @css.KeywordGroup::Color
  assert_true(keyword is @css.KeywordGroup::Color)
  let state : @shared.State = @css.State::new(dialect~)
  let old : @css.State = state
  assert_eq(
    old.tokenize_line(".x { color: red; }"),
    @shared.tokenize(".x { color: red; }", dialect~)[0],
  )
}
