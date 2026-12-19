// Regression tests for review findings on the CoffeeScript lexer.

///|
fn cs(source : String) -> String {
  @syntax.render(source, @coffeescript.mode().tokenizer().tokenize(source)[:])
}

///|
fn ls(source : String) -> String {
  let tokenizer = @coffeescript.mode(dialect=LiveScript).tokenizer()
  @syntax.render(source, tokenizer.tokenize(source)[:])
}

///|
test "a backslash at the end of an interpolated string" {
  for source in ["\"#{\"\\", "\"#{'\\", "///#{\"\\"] {
    for
      tokenizer in [
        @coffeescript.mode().tokenizer(),
        @coffeescript.mode(dialect=LiveScript).tokenizer(),
      ] {
      for token in tokenizer.tokenize(source)[0] {
        assert_true(token.end <= source.length())
      }
    }
  }
}

///|
test "a regular expression right after an operator" {
  assert_true(cs("x=/foo/g").contains("[regexp /foo/g]"))
  assert_true(cs("ok = !/^\\d+$/.test(s)").contains("[regexp /^\\d+$/]"))
  assert_true(cs("a /= 2").contains("[operator /=]"))
}

///|
test "embedded JavaScript and word lists span lines" {
  let out = cs(
    (
      #|js = `function() {
      #|  return 1
      #|}`
      #|x = 1
    ),
  )
  assert_true(out.contains("2|[string   return 1]"))
  assert_true(out.contains("3|[string }`]"))
  assert_true(out.contains("4|[variable x]"))
  let words = ls(
    (
      #|words = <[
      #|  foo
      #|]>
      #|x = 1
    ),
  )
  assert_true(words.contains("2|[string   foo]"))
  assert_true(words.contains("3|[string ]>]"))
  assert_true(words.contains("4|[variable x]"))
}
