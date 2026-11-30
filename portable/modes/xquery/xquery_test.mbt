///|
fn styled(state : @xquery.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "qualified names, variables and numeric exponents retain word classifications" {
  let s = @xquery.State::new()
  let row = styled(s, "let $x := 23.5E-2 return 'urn:a':get($x)")
  for
    (text, style) in [
      ("let", "keyword"),
      ("$x", "variable"),
      (":=", "keyword"),
      ("23.5E-2", "atom"),
      ("'urn:a':get", "variable def"),
    ] {
    assert_true(row.contains((text, Some(style))))
  }
  let space = @xquery.State::new().tokenize_line("😀")
  assert_eq(space, [{ start: 0, end: 2, style: Some("variable"), }])
}

///|
test "tag attributes, processing instructions and comments continue across lines" {
  let s = @xquery.State::new()
  let open = styled(s, "<out key='v'>")
  assert_true(open.contains(("<out ", Some("tag"))))
  assert_true(open.contains(("key", Some("attribute"))))
  let comment = styled(s, "{(: café (: inner :) 😀")
  assert_true(comment.contains(("(: café (: inner :) 😀", Some("comment"))))
  let close = styled(s, "done :) 9}</out>")
  assert_true(close.contains(("done :)", Some("comment"))))
  assert_true(close.contains(("9", Some("atom"))))
  assert_true(
    styled(s, "<?target done?>").contains(
      ("<?target done?>", Some("comment meta")),
    ),
  )
}

///|
test "incomplete quoted variable names terminate at end of line" {
  assert_eq(styled(@xquery.State::new(), "$\"unfinished"), [
    ("$\"unfinished", Some("variable")),
  ])
  let tag = "<" + "x".repeat(16000) + ">"
  assert_eq(@xquery.State::new().tokenize_line(tag), [
    { start: 0, end: tag.length(), style: Some("tag"), },
  ])
}

///|
test "quote lookup accepts only offsets within the UTF-16 text" {
  let line = "😀x\""
  for from in [-1, line.length(), line.length() + 1] {
    assert_eq(@xquery.next_quote_boundary(line, '"', from), None)
  }
  assert_eq(@xquery.next_quote_boundary(line, '"', 1), Some(3))
}
