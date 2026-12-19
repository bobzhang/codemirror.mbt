// Regressions from review: each case is a line that used to break the
// state, or the tokens, for the rest of the file.

///|
fn rendered(source : String) -> Array[String] {
  let tokens = @php.mode().tokenizer().tokenize(source)
  @syntax.lines(source).mapi((i, line) => {
    @syntax.render_line(line, tokens[i][:])
  })
}

///|
test "a ] inside a string does not end an attribute" {
  let out = rendered("<?php\n#[Regex('/]/')]\nclass Foo {}")
  assert_eq(out[1], "[meta #[Regex('/]/')]]")
  assert_eq(out[2], "[keyword class] [type+declaration Foo] [punctuation {}]")
}
