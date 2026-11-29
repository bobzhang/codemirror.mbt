///|
fn styles(spans : Array[@tokenizer.Span]) -> Array[String?] {
  spans.map(s => s.style)
}

///|
test "SETEXT headings use the following physical line and leave a new paragraph unstyled" {
  let parsed = @markdown.tokenize("Title\r\n=====\n\nSecond\n---\n\nNext")
  assert_eq(styles(parsed[0]), [Some("header header-1")])
  assert_eq(styles(parsed[1]), [Some("header header-1")])
  assert_eq(styles(parsed[3]), [Some("header header-2")])
  assert_eq(styles(parsed[4]), [Some("header header-2")])
  assert_eq(styles(parsed[6]), [None])
  let s = @markdown.State::new()
  assert_eq(
    styles(s.tokenize_line("Title", next_line="=====")),
    styles(parsed[0]),
  )
}

///|
test "nested HTML resumes Markdown emphasis only after the enclosing element closes" {
  let s = @markdown.State::new()
  assert_true(styles(s.tokenize_line("<div><em>")).contains(Some("tag")))
  assert_true(
    !styles(s.tokenize_line("**inside**</em>")).contains(Some("strong")),
  )
  let next = s.tokenize_line("</div> **outside**")
  assert_true(styles(next).contains(Some("strong")))
  let scripts = s.tokenize_line("<script>const x='😀'</script> *after*")
  assert_true(styles(scripts).contains(Some("keyword")))
  assert_true(styles(scripts).contains(Some("em")))
}

///|
test "fence resolver adapts the existing stateful CMake line scanner and closes before delegation" {
  let mut created = 0
  let s = @markdown.State::new(resolve_fence=name => {
    if name != "cmake" {
      return None
    }
    created += 1
    let cm = @cmake.State::new()
    Some(@markdown.FencedMode::new((line, _) => cm.tokenize_line(line)))
  })
  ignore(s.tokenize_line("```cmake"))
  assert_true(styles(s.tokenize_line("set(VAR \"start")).contains(Some("def")))
  assert_true(styles(s.tokenize_line("continued\")")).contains(Some("string")))
  assert_eq(styles(s.tokenize_line("```")), [Some("comment")])
  assert_true(styles(s.tokenize_line("*emphasis*")).contains(Some("em")))
  ignore(s.tokenize_line("```unknown"))
  assert_eq(styles(s.tokenize_line("*still fenced*")), [Some("comment")])
  ignore(s.tokenize_line("```"))
  ignore(s.tokenize_line("~~~cmake"))
  assert_eq(created, 2)
}

///|
test "astral text and escaped characters have scalar-aligned UTF-16 spans" {
  let line = "😀*😀* \\😀 end"
  let spans = @markdown.State::new().tokenize_line(line)
  assert_eq(spans.last().unwrap().end, line.length())
  for span in spans {
    assert_false(line.get(span.start) is Some(0xDC00..<=0xDFFF))
    assert_false(line.get(span.end) is Some(0xDC00..<=0xDFFF))
  }
}
