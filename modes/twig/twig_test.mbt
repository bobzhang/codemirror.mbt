///|
fn styled(s : @twig.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "word boundaries, compound atoms, arithmetic numbers and trim markers" {
  let s = @twig.State::new()
  let got = styled(
    s, "{%- if x is divisible by(3) or y is same as(false) and z=2*3.14 -%}",
  )
  for
    t in [
      ("{%-", Some("tag")),
      (" if", Some("keyword")),
      (" is", Some("keyword")),
      (" divisible by", Some("atom")),
      ("3", Some("number")),
      (" same as", Some("atom")),
      ("false", Some("atom")),
      ("2*3.14", Some("number")),
      ("-%}", Some("tag")),
    ] {
    assert_true(got.contains(t))
  }
  let row = styled(s, "{{ same ask divisible  by true_ null }}")
  assert_eq(row.filter(t => t.1 == Some("atom")), [(" null", Some("atom"))])
}

///|
test "line state and scalar boundaries continue through quotes and comments" {
  let s = @twig.State::new()
  ignore(styled(s, "{{ 'start"))
  assert_eq(styled(s, "😀' -}}")[0], ("😀", Some("string")))
  ignore(styled(s, "{# first"))
  assert_eq(styled(s, "😀#}#}}done")[0], ("😀#}#}}", Some("comment")))
  let lone = @twig.tokenize("{😀\r\n\r{{- true -}}")
  assert_eq(lone[0].last().unwrap(), { start: 0, end: 3, style: None, })
  assert_eq(lone[1], [])
  assert_eq(lone[2].last().unwrap().style, Some("tag"))
}

///|
test "the HTML base and its JavaScript child resume across Twig islands" {
  let html = @htmlmixed.State::new()
  let s = @twig.State::new(base=ln => html.line_reader(ln))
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

///|
test "the first multiplex callback reads a complete Twig comment" {
  let s = @twig.State::new(base=line => _ => (line.text.length(), Some("base")))
  let tokens = styled(s, "a{# }} #}inside}}{{ x }}outside")
  assert_eq(tokens[0], ("a", Some("base")))
  assert_eq(tokens[1], ("{# }} #}", Some("comment")))
  assert_eq(tokens.last().unwrap(), ("outside", Some("base")))
}
