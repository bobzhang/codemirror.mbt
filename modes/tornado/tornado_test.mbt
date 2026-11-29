///|
fn styled(state : @tornado.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "Tornado preserves the leading code unit of a keyword and the text before openers" {
  let state = @tornado.State::new(inner_only=true)
  assert_eq(styled(state, "text{{ if }}"), [
    ("text{{", Some("tag")),
    (" if", Some("keyword")),
    (" ", Some("string")),
    ("}}", Some("tag")),
  ])
  assert_eq(styled(state, "{#😀if #}"), [
    ("{#", Some("tag")),
    ("😀", Some("comment")),
    ("if", Some("keyword")),
    (" ", Some("comment")),
    ("#}", Some("tag")),
  ])
  let long = state.tokenize_line("{{" + "q".repeat(10000))
  assert_eq(long.last().unwrap().end, 10002)
}

///|
test "the overlay and HTML child retain independent modes between lines" {
  let s = @tornado.State::new()
  ignore(styled(s, "<style>a {"))
  let css = styled(s, "color: red;")
  assert_true(css.contains(("color", Some("property"))))
  ignore(styled(s, "</style><script>/* open"))
  let template = styled(s, "{{ if")
  assert_true(template.contains(("{{", Some("tag"))))
  assert_true(template.contains((" if", Some("keyword"))))
  assert_eq(s.tokenize_line(""), [])
  let js = styled(s, "}}closed */ const n = 1;</script>")
  assert_true(js.contains(("}}", Some("tag"))))
  assert_true(js.contains(("closed */", Some("comment"))))
  assert_true(js.contains(("const", Some("keyword"))))
}
