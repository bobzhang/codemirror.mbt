// Regression tests for review findings on the troff mode.

///|
test "a quoted size escape" {
  let source = "\\s'12'text \\s+'2'more"
  let out = @syntax.render(
    source,
    @troff.mode().tokenizer().tokenize(source)[:],
  )
  assert_true(out.contains("[escape \\s'12']text"))
  assert_true(out.contains("[escape \\s+'2']more"))
}
