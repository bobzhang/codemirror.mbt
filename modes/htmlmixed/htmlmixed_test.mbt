///|
fn styled(state : @htmlmixed.State, line : String) -> Array[(String, String?)] {
  state
  .tokenize_line(line)
  .map(span => (line[span.start:span.end].to_owned(), span.style))
}

///|
test "HTML, JavaScript and CSS resume on the same line at scalar-aligned UTF-16 offsets" {
  let state = @htmlmixed.State::new()
  let tokens = styled(
    state, "<script>let x='😀';</SCRIPT ><style>body{color:red}</style><p>😀</p>",
  )
  assert_true(tokens.contains(("let", Some("keyword"))))
  assert_true(tokens.contains(("'😀'", Some("string"))))
  assert_true(tokens.contains(("color", Some("property"))))
  assert_true(tokens.contains(("p", Some("tag"))))
  assert_true(tokens.contains(("😀", None)))
  assert_eq(@htmlmixed.tokenize("<script>\r\n\r</script>\n").length(), 4)
}

///|
test "default attribute matching, explicit JSON and unknown MIME use the upstream fallback" {
  let s = @htmlmixed.State::new()
  for mime in ["application/json", "text/plain", "application/X-other"] {
    let text = "<script type=\"" + mime + "\">let x = 1</script>"
    assert_true(styled(s, text).contains(("let x = 1", None)))
  }
  assert_true(
    styled(s, "<SCRIPT lang='BaBel' type='x'>return 1</SCRIPT>").contains(
      ("return", Some("keyword")),
    ),
  )
  assert_true(
    styled(s, "<style type='x-stylesheet'>body{color:red}</style>").contains(
      ("color", Some("property")),
    ),
  )
}

///|
test "embedded string tokens stop at closing tags and indentation follows the active language" {
  let s = @htmlmixed.State::new(indent_unit=3)
  ignore(s.tokenize_line("\t<div><script type=", tab_size=4))
  ignore(s.tokenize_line("'text/javascript'>if (x) {"))
  assert_true(s.indent("next").unwrap_or(0) > 0)
  let tokens = styled(s, "const str = 'before </  ScRiPt > text")
  assert_true(tokens.contains(("'before ", Some("string"))))
  assert_true(tokens.contains(("text", None)))
  ignore(s.tokenize_line("<script type='unknown'>"))
  assert_eq(s.indent("anything"), None)
  assert_true(s.indent("  </script>") is Some(_))
}
