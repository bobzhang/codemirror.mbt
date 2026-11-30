///|
fn styled(s : @htmlembedded.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "comments take precedence over script openers and all four child dialects resume HTML" {
  for
    (script, code, token) in [
      (@htmlembedded.Script::JavaScript, "let n=1;", "let"),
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
  for language in [@htmlembedded.Script::Java, @htmlembedded.Script::CSharp] {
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
      (@htmlembedded.Script::Ruby, "def"),
      (@htmlembedded.Script::Java, "class"),
      (@htmlembedded.Script::CSharp, "class"),
      (@htmlembedded.Script::JavaScript, "const"),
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

///|
test "raw async can look past HTML closing tags with overlapping comment chains" {
  let state = @htmlembedded.State::new(script=JavaScript)
  let text = "<%0%>" + "<script>async /*</script>*/ /*".repeat(1024) + "*/ f"
  let read = state.raw_line_reader(@tokenizer.Line::new(text))
  let mut words = 0
  let mut pos = 0
  while pos < text.length() {
    let (end, style) = read(pos, pos)
    if style == Some("keyword") && text[pos:end] == "async" {
      words += 1
    }
    pos = end
  }
  assert_eq(words, 1024)
}

///|
test "long overlapping openers skip directly over the active script" {
  let marker = "a".repeat(8192)
  let state = @htmlembedded.State::new(open=marker, close="|")
  let text = marker + marker + "|x"
  let read = state.raw_line_reader(@tokenizer.Line::new(text))
  assert_eq(read(0, 0), (8192, None))
  assert_eq(read(8192, 8192), (16384, None))
  assert_eq(read(16384, 16384), (16385, None))
  assert_eq(read(16385, 16385), (16386, None))
  assert_eq(read(0, 0), (8192, None))
}

///|
test "extreme signed word starts and columns stay on the physical line" {
  let part = @tokenizer.Line::new("a\tb", tab_size=4).segment(1, 3)
  assert_eq(part.column(2147483647), 5)
  assert_eq(part.column(-2147483648), 0)
  let s = @htmlembedded.State::new(script=JavaScript)
  ignore(s.tokenize_line("<%"))
  let read = s.raw_line_reader(@tokenizer.Line::new("const").segment(1, 5))
  assert_eq(read(2147483647, 0), (4, Some("variable")))
  let at_start = start => {
    let js = @htmlembedded.State::new(script=JavaScript)
    ignore(js.tokenize_line("<%"))
    let callback = js.raw_line_reader(@tokenizer.Line::new("const%>"))
    callback(start, 1)
  }
  assert_eq(at_start(-2147483648), at_start(-1000))
}

///|
test "progressive templates inherit HTMLMixed closing-tag boundaries" {
  let row = styled(
    @htmlembedded.State::new(),
    "<script>\\`x</script>".repeat(1024),
  )
  assert_eq(row.filter(t => t == ("`x", Some("string-2"))).length(), 1024)
  let html = "<script>async /*</script>*/ f"
  let template = @htmlembedded.State::new().tokenize_line(html)
  assert_eq(template, @htmlmixed.State::new().tokenize_line(html))
  assert_true(
    template.contains({ start: 8, end: 13, style: Some("variable"), }),
  )
}

///|
test "JSP uses the supplied physical column after a host rewinds start" {
  // StringStream caches its highest measured start. On these artificial
  // rewinds it reports column 2. The supplied UTF-16 offset 0 has column 0,
  // so JSP's aligned indentation is column 1 within or across script regions.
  for (line, rewind) in [("<%(a)(1", 5), ("<%(a)%><%(a)(1", 7)] {
    let s = @htmlembedded.State::new(script=Java)
    let read = s.raw_line_reader(@tokenizer.Line::new(line))
    for pos = 0; pos < line.length(); {
      let (end, _) = read(if pos < rewind { pos } else { 0 }, pos)
      assert_true(end > pos)
      continue end
    }
    assert_eq(s.indent("x"), Some(1))
  }
}

///|
test "clamped C-like type lookbehind and nested signed fragment origins" {
  for script in [@htmlembedded.Script::Java, CSharp] {
    let s = @htmlembedded.State::new(script~)
    ignore(s.tokenize_line("<%"))
    let read = s.raw_line_reader(@tokenizer.Line::new("xf()*").segment(1, 5))
    assert_eq(read(2147483647, 0), (1, Some("def")))
  }
  let p = @tokenizer.Line::new("x\ty", tab_size=4, start=-2147483647).segment(
    2, 3,
  )
  assert_eq(p.indentation(), p.segment(0, 1).indentation())
}

///|
test "a token start past the script cutoff counts virtual columns" {
  for script in [@htmlembedded.Script::Java, CSharp] {
    let state = @htmlembedded.State::new(script~)
    let read = state.raw_line_reader(@tokenizer.Line::new("<%(1%>\ttext"))
    assert_eq(read(0, 0).0, 2)
    assert_eq(read(7, 2).0, 3)
    assert_eq(read(3, 3).0, 4)
    assert_eq(state.indent("x"), Some(8))
  }
}

///|
test "an out-of-range EJS start cannot wrap into a fragment's arrow lookahead" {
  fn parameter(start : Int32) -> String? {
    let s = @htmlembedded.State::new(script=JavaScript)
    ignore(s.tokenize_line("<%"))
    let line = @tokenizer.Line::new("x (a)=>a", start=1)
    let read = s.raw_line_reader(line.segment(1, 8))
    ignore(read(start, 0))
    ignore(read(1, 1))
    read(2, 2).1
  }
  assert_eq(parameter(20), Some("variable"))
  assert_eq(parameter(2147483647), parameter(20))
}
