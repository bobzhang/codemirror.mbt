///|
test "JavaScript action blocks share its incremental scope and nested brace depth" {
  let js = @javascript.State::new()
  let s = @ebnf.State::new(braces_mode=source => js.line_reader(source))
  fn tokens(s : @ebnf.State, text : String) -> Array[(String, String?)] {
    s.tokenize_line(text).map(t => (text[t.start:t.end].to_owned(), t.style))
  }
  let first = tokens(s, "calc: { function f(arg) {")
  assert_true(first.contains(("{", Some("matchingbracket"))))
  assert_true(first.contains(("function", Some("keyword"))))
  assert_true(first.contains(("arg", Some("def"))))
  let next = tokens(s, "  return arg; } } next: rule")
  assert_true(next.contains(("arg", Some("variable-2"))))
  assert_true(next.contains(("}", Some("matchingbracket"))))
  assert_true(next.contains(("next", Some("def"))))
}
