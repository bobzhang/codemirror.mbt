///|
test "the HTML base and its JavaScript child resume across Twig islands" {
  let html = @htmlmixed.State::new()
  let s = @twig.State::new(base=ln => html.line_reader(ln))
  fn styled(state : @twig.State, line : String) -> Array[(String, String?)] {
    state
    .tokenize_line(line)
    .map(t => (line[t.start:t.end].to_owned(), t.style))
  }
  let a = styled(s, "<b title='{{ x }}'>{% if ok %}<i>😀</i>{% endif %}</b>")
  for
    t in [
      ("b", Some("tag")),
      ("title", Some("attribute")),
      (" if", Some("keyword")),
      ("i", Some("tag")),
      (" endif", Some("keyword")),
    ] {
    assert_true(a.contains(t))
  }
  ignore(styled(s, "<script>const x ="))
  let b = styled(s, "1 + {{ value }} + 2;</script>")
  assert_true(b.contains(("2", Some("number"))))
  assert_true(b.contains(("script", Some("tag"))))
}
