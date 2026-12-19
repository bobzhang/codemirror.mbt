// Regression tests for review findings on the stylus mode.

///|
fn styl(source : String) -> String {
  @syntax.render(source, @stylus.mode().tokenizer().tokenize(source)[:])
}

///|
test "a block comment opened after code continues" {
  let out = styl(
    (
      #|body
      #|  color red /* start
      #|  still comment */
      #|  margin 0
    ),
  )
  assert_true(out.contains("3|[comment   still comment */]"))
  assert_true(out.contains("4|  [property margin]"))
}

///|
test "comments and strings hide each other's delimiters" {
  let out = styl(
    (
      #|a
      #|  content "a\" // b"
      #|  color red /* a // b */ blue
      #|div /* note */ span
      #|  margin 0
    ),
  )
  assert_true(out.contains("2|  [property content] [string \"a\\\" // b\"]"))
  assert_true(
    out.contains("[comment /* a // b */] [variable+builtin+readonly blue]"),
  )
  assert_true(out.contains("4|[tag div] [comment /* note */] [tag span]"))
}
