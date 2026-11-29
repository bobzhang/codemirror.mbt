///|
fn tokens(state : @jinja2.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "template tags, numbers and whitespace-sensitive keywords" {
  let s = @jinja2.State::new()
  let t = tokens(s, "{%- if x=3+4.5 and true -%}")
  for
    pair in [
      ("{%-", Some("tag")),
      (" if", Some("keyword")),
      ("3+4.5", Some("number")),
      (" and", Some("keyword")),
      (" true", Some("atom")),
      ("-%}", Some("tag")),
    ] {
    assert_true(t.contains(pair))
  }
}

///|
test "multiline comment, strings and balanced line statements" {
  let s = @jinja2.State::new()
  assert_eq(tokens(s, "{# 😀"), [("{# 😀", Some("comment"))])
  assert_true(tokens(s, "done #}#} x").contains(("done #}#}", Some("comment"))))
  ignore(tokens(s, "#if ("))
  assert_true(tokens(s, " true)").contains((" true", Some("atom"))))
  assert_true(tokens(s, "plain").iter().all(t => t.1 == None))
  ignore(tokens(s, "{{ 'open"))
  assert_true(tokens(s, "😀' }}").contains(("😀", Some("string"))))
}
