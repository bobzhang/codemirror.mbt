///|
fn styled(state : @django.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "properties, filters, string escapes and word boundaries" {
  let s = @django.State::new(inner_only=true)
  let row = styled(s, "{{ item.user|lower }} {% if 12.3 and 1.2x == value %}")
  for
    (text, style) in [
      ("item", "variable"),
      ("user", "property"),
      ("lower", "variable-2"),
      ("if", "keyword"),
      ("12.3", "number"),
      ("and", "keyword"),
      ("1", "number"),
      ("2x", "variable"),
      ("=", "null"),
    ] {
    assert_true(row.contains((text, Some(style))))
  }
  let bad = styled(s, "{{ key.!😀next }}")
  assert_true(bad.contains((".!😀", Some("error"))))
  ignore(styled(s, "{{ 'open\\"))
  let quote = styled(s, "'still' }}")
  assert_eq(quote[0], ("'", Some("string")))
  assert_eq(quote.last().unwrap(), ("}}", Some("tag")))
}

///|
test "the HTML and template states continue through comments and line breaks" {
  let s = @django.State::new()
  ignore(styled(s, "<style>a{color:red}</style><script>/* {% comment %}"))
  let comment = styled(
    s, "😀the template {% endcomment %} */ const end = 42;</script>",
  )
  assert_true(comment.contains(("😀", Some("comment"))))
  assert_true(comment.contains(("endcomment", Some("keyword"))))
  assert_true(comment.contains(("const", Some("keyword"))))
  assert_true(comment.contains(("42", Some("number"))))
  let inner = @django.State::new(inner_only=true)
  ignore(styled(inner, "{# x\u2028#}"))
  assert_eq(styled(inner, "still#}"), [("still#}", Some("comment"))])
  assert_eq(styled(inner, "text"), [("text", None)])
}

///|
test "HTML overlay reuses searches for unclosed comments across sibling style elements" {
  let text = "<style>/*x</style>".repeat(1024)
  let spans = @django.State::new().tokenize_line(text)
  assert_eq(spans.filter(t => t.style == Some("comment")).length(), 1024)
  assert_eq(spans.last().unwrap().end, text.length())
}
