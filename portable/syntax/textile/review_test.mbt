// Regression tests for review findings on the textile mode.

///|
test "rows after a table signature are table rows" {
  let source =
    #|table(striped).
    #||_. Header |_. Value |
    #|| a | b |
  let out = @syntax.render(
    source,
    @textile.mode().tokenizer().tokenize(source)[:],
  )
  assert_true(out.contains("2|[punctuation |][meta _.] Header [punctuation |]"))
  assert_true(out.contains("3|[punctuation |] a [punctuation |]"))
}
