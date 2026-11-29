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

///|
test "bounded Java and C# calls preserve type lookbehind through the delimiter" {
  for language in [@htmlembedded.Java, @htmlembedded.CSharp] {
    let s = @htmlembedded.State::new(
      script=language,
      open="<?java>",
      close="?>",
    )
    let row = s.tokenize_line("<?java>f()?>")
    assert_true(row.contains({ start: 7, end: 8, style: Some("def"), }))
  }
}

///|
test "the child sees only indentation before a whitespace-prefixed opener" {
  let s = @htmlembedded.State::new(open=" {{", close="}}")
  ignore(s.tokenize_line("  {{x}}<div>"))
  assert_eq(s.indent("next"), Some(3))
}

///|
test "HTML sibling comments share failed terminator searches" {
  let row = @htmlembedded.State::new().tokenize_line(
    "<style>/*😀</style>".repeat(1500),
  )
  assert_eq(row.filter(t => t.style == Some("comment")).length(), 1500)
}

///|
test "reopened script regions share their mode instance and start fresh parser state" {
  let s = @htmlembedded.State::new(script=JavaScript)
  ignore(s.tokenize_line("<% if (ok) { %>"))
  ignore(s.tokenize_line("<% \\u0061();"))
  assert_eq(s.indent("next"), Some(4))
}

///|
test "many whitespace-delimited Java islands share physical type lookbehind" {
  let s = @htmlembedded.State::new(script=Java, open="\t", close="\t")
  let line = "x" + "\t \t".repeat(2000)
  assert_eq(s.tokenize_line(line).last().unwrap().end, line.length())
}

///|
test "script keywords can start before a host fragment" {
  for
    (script, word) in [
      (@htmlembedded.Ruby, "def"),
      (@htmlembedded.Java, "class"),
      (@htmlembedded.CSharp, "class"),
      (@htmlembedded.JavaScript, "const"),
    ] {
    let state = @htmlembedded.State::new(script~)
    ignore(state.tokenize_line("<%"))
    let text = @tokenizer.Line::new(word)
    let read = state.raw_line_reader(text.segment(1, word.length()))
    assert_eq(read(-1, 0), (word.length() - 1, Some("keyword")))
  }
}

///|
test "held token starts across repeated ERB regions" {
  let state = @htmlembedded.State::new(script=Ruby)
  let text = @tokenizer.Line::new("<%x%>".repeat(2048))
  let read = state.raw_line_reader(text)
  for pos = 0; pos < text.text.length(); {
    let (end, _) = read(0, pos)
    assert_true(end > pos)
    continue end
  }
}

///|
test "a retained raw reader follows the active script region" {
  let s = @htmlembedded.State::new(script=Ruby)
  ignore(s.tokenize_line("<%"))
  let read = s.raw_line_reader(@tokenizer.Line::new("def"))
  assert_eq(read(0, 0), (3, Some("keyword")))
  ignore(s.tokenize_line("%><% '"))
  assert_eq(read(0, 0), (3, Some("string")))
}

///|
test "a held physical token start controls the EJS HTML-style line comment" {
  let read = @htmlembedded.State::new(script=JavaScript).raw_line_reader(
    @tokenizer.Line::new("<%  -->(%>"),
  )
  assert_eq(read(0, 0), (2, None))
  assert_eq(read(0, 2), (4, None))
  assert_eq(read(0, 4), (8, Some("comment")))
}

///|
test "a host-supplied prefix completes the HTML script tag" {
  let s = @htmlembedded.State::new(script=JavaScript)
  let line = @tokenizer.Line::new("<script>let n=1")
  assert_eq(s.raw_line_reader(line)(0, 0), (1, Some("tag bracket")))
  let read = s.raw_line_reader(line.segment(2, line.text.length()))
  assert_eq(read(-1, 0), (5, Some("tag")))
  assert_eq(read(5, 5), (6, Some("tag bracket")))
  assert_eq(read(6, 6), (9, Some("keyword")))
}

///|
test "tabs past a script cutoff are hidden from the child indentation" {
  let s = @htmlembedded.State::new(script=Java)
  ignore(s.tokenize_line("<%"))
  let read = s.raw_line_reader(
    @tokenizer.Line::new("(x %>\t\tX", tab_size=4, start=7),
  )
  assert_eq(read(0, 0).0, 1)
  assert_eq(read(1, 1).0, 2)
  assert_eq(s.indent("x"), Some(-6))
}
