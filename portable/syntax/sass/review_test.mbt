// Regression tests for review findings on the sass mode.

///|
test "a closed comment inside a selector" {
  let source = "div /* note */ span\n  margin: 0"
  let out = @syntax.render(source, @sass.mode().tokenizer().tokenize(source)[:])
  assert_true(out.contains("1|[tag div] [comment /* note */] [tag span]"))
}
