///|
fn styled(s : @htmlembedded.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "comments take precedence over script openers and all four child dialects resume HTML" {
  for
    (script, code, token) in [
      (@htmlembedded.JavaScript, "let n=1;", "let"),
      (Ruby, "def n", "def"),
      (Java, "class B", "class"),
      (CSharp, "class C", "class"),
    ] {
    let s = @htmlembedded.State::new(script~)
    let row = styled(
      s,
      "<b title='<%= 1 %>'><%-- 😀 --%><% " + code + " %></b>",
    )
    assert_true(row.contains(("<%--", Some("comment comment-open"))))
    assert_true(row.contains((" 😀 ", Some("comment"))))
    assert_true(row.contains(("--%>", Some("comment comment-close"))))
    assert_true(row.contains((token, Some("keyword"))))
    assert_true(row.contains(("b", Some("tag"))))
  }
}

///|
test "an ERB region can span lines and a closing delimiter truncates a child string" {
  let s = @htmlembedded.State::new(script=Ruby)
  ignore(styled(s, "<p><% def title"))
  assert_true(s.indent("body") is Some(i) && i > 0)
  ignore(styled(s, "  s = \"😀"))
  let row = styled(s, "still %>text</p>")
  assert_true(row.contains(("still ", Some("string"))))
  assert_true(row.contains(("%>", None)))
  assert_true(row.contains(("p", Some("tag"))))
}

///|
test "custom literal markers and raw host cursors" {
  let s = @htmlembedded.State::new(script=JavaScript, open="<?js", close="?>")
  assert_true(
    styled(s, "<i><?js const x=1 ?>a</i>").contains(("const", Some("keyword"))),
  )
  let raw = @htmlembedded.State::new(script=Ruby)
  ignore(raw.tokenize_line("<%"))
  let read = raw.raw_line_reader(@tokenizer.Line::new("let 😀 %>"))
  assert_eq(read(0, 0).0, 3)
  assert_eq(read(3, 3).0, 4)
  let row = @htmlembedded.tokenize("<%--😀\n🌙--%>", script=Ruby)
  assert_eq(row[1][0], { start: 0, end: 2, style: Some("comment"), })
}

///|
test "many bounded script islands preserve fragment offsets" {
  let s = @htmlembedded.State::new(script=Ruby)
  let parsed = s.tokenize_line("<b><%= 1 %></b>".repeat(1000))
  assert_eq(parsed.filter(t => t.style == Some("number")).length(), 1000)
  assert_eq(parsed.last().unwrap().end, 15000)
}
