///|
fn tokens(s : @groovy.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "keywords, labels, annotations, numeric and property boundaries" {
  let st = @groovy.State::new()
  assert_eq(tokens(st, "@foo.bar class Demo")[0], ("@foo.bar", Some("meta")))
  assert_eq(tokens(st, "foo: true")[0], ("foo:", Some("property")))
  assert_eq(tokens(st, "obj.class")[2], ("class", Some("property")))
  assert_eq(tokens(st, "1e+2")[0], ("1e", Some("number")))
  assert_eq(tokens(st, "return /a\\/b/")[2], ("/a\\/b/", Some("string")))
}

///|
test "triple strings, interpolated names, braces and comments persist between lines" {
  let st = @groovy.State::new()
  assert_eq(tokens(st, "\"\"\"a $name.value")[0], ("\"\"\"a $", Some("string")))
  assert_eq(tokens(st, "x\"\"\"")[0], ("x\"\"\"", Some("string")))
  let tpl = tokens(st, "\"${a+b}\"")
  assert_eq(tpl[0], ("\"${", Some("string")))
  assert_eq(tpl[1], ("a", Some("variable")))
  assert_eq(tpl.last(), Some(("}\"", Some("string"))))
  assert_eq(tokens(st, "/*😀")[0], ("/*😀", Some("comment")))
  assert_eq(tokens(st, "𠮷*/x")[0], ("𠮷*/", Some("comment")))
  assert_eq(@groovy.tokenize("def x\r\n\r").length(), 3)
}

///|
test "a bare non-BMP scalar has aligned spans and both lexical transitions" {
  let state = @groovy.State::new()
  let line = "😀class"
  let spans = state.tokenize_line(line)
  assert_eq(spans.map(t => (t.start, t.end, t.style)), [
    (0, 2, Some("variable")),
    (2, 7, Some("variable")),
  ])
}
