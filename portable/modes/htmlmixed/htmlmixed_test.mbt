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

///|
test "many inline children and attributes share their line's absolute offsets" {
  let s = @htmlmixed.State::new()
  let scripts = "<script>x</script>".repeat(1000)
  let spans = s.tokenize_line(scripts)
  assert_eq(spans.filter(t => t.style == Some("variable")).length(), 1000)
  assert_eq(spans.last().unwrap().end, scripts.length())
  let data = "<script" + " data-x='value'".repeat(1000) + " type='text/plain'>"
  ignore(s.tokenize_line(data))
  assert_eq(styled(s, "outside JS</script>")[0], ("outside JS", None))
}

///|
test "unterminated comments are confined to each embedded CSS fragment" {
  let line = "<style>/*😀</StYLe >".repeat(1000)
  let spans = @htmlmixed.State::new().tokenize_line(line)
  assert_eq(spans.filter(t => t.style == Some("comment")).length(), 1000)
  assert_eq(spans.last().unwrap().end, line.length())
}

///|
test "embedded JavaScript sees the physical prefix, but lookahead ends at its closing element" {
  let s = @htmlmixed.State::new()
  let close_comment = styled(s, "<script>-->x()</script>")
  assert_true(close_comment.contains(("-->", Some("operator"))))
  assert_true(close_comment.contains(("x", Some("variable"))))
  // The editor lets async look past </script> to find */ f in outer HTML.
  // A standalone script ends at its delimiter, so this async is an identifier.
  assert_true(
    styled(s, "<script>async /*</script>*/ f").contains(
      ("async", Some("variable")),
    ),
  )
}

///|
test "sibling scripts reuse indentation within deeply nested inline tags" {
  let n = 1000
  let line = "<div>".repeat(n) +
    "<script>x</script>".repeat(n) +
    "</div>".repeat(n)
  let s = @htmlmixed.State::new(indent_unit=3)
  let spans = s.tokenize_line(line)
  assert_eq(spans.filter(t => t.style == Some("variable")).length(), n)
  assert_eq(s.indent(""), Some(0))
}

///|
test "raw closing markup retains a leading half of a parent-consumed scalar" {
  let s = @htmlmixed.State::new()
  ignore(s.tokenize_line("<script"))
  let read = s.raw_line_reader(@tokenizer.Line::new("😀>const x"))
  assert_eq(read(1, 2), (3, Some("tag bracket")))
  assert_eq(read(3, 3), (10, None))
}

///|
test "CSS classifies the complete word after a host consumes its Unicode prefix" {
  let s = @htmlmixed.State::new()
  ignore(s.tokenize_line("<style>a {"))
  let property = s.raw_line_reader(@tokenizer.Line::new("bacKground:"))
  assert_eq(property(0, 4), (10, Some("property")))
  assert_eq(property(10, 10), (11, None))
  let color = s.raw_line_reader(@tokenizer.Line::new("darKKhaKi"))
  assert_eq(color(0, 5), (9, Some("keyword")))
}

///|
test "raw siblings share physical searches across comments, regexp classes and CSS URLs" {
  for
    (part, style) in [
      ("<script>/*x</script>", "comment"),
      ("<script>const r=/[x</script>", "string-2"),
      ("<style>a{background:url(x</style>", "string"),
    ] {
    let line = part.repeat(512)
    let state = @htmlmixed.State::new()
    let raw = state.raw_line_reader(@tokenizer.Line::new(line))
    let mut count = 0
    for pos = 0; pos < line.length(); {
      let (end, sty) = raw(pos, pos)
      if sty == Some(style) {
        count += 1
      }
      continue end
    }
    assert_eq(count, 512)
  }
}

///|
test "resuming an earlier raw reader follows the currently active embedded state" {
  let line = "<script>x</script><style>a{color:red}</style>"
  let s = @htmlmixed.State::new()
  let source = @tokenizer.Line::new(line)
  let a = s.raw_line_reader(source)
  let b = s.raw_line_reader(source)
  let mut pos = 0
  while pos < 9 {
    pos = a(pos, pos).0
  }
  while pos < 25 {
    pos = b(pos, pos).0
  }
  let mut found = false
  while pos < line.length() {
    let (end, style) = a(pos, pos)
    if style == Some("property") {
      found = true
    }
    pos = end
  }
  assert_true(found)
}

///|
test "a raw attribute callback past the visible end separates the next attribute" {
  let state = @htmlmixed.State::new()
  ignore(state.tokenize_line("<script"))
  let read = state.raw_line_reader(@tokenizer.Line::new(" foo"))
  assert_eq(read(0, 5), (5, Some("attribute")))
  ignore(state.tokenize_line("type='text/plain'>"))
  let plain = state.raw_line_reader(@tokenizer.Line::new("const n=1"))
  assert_eq(plain(0, 0), (9, None))
  assert_eq(plain(0, 0x7FFF_FFFF), (9, None))
}

///|
test "a clipped surrogate in an XML tag cannot select the literal replacement-character mode" {
  let mut selected = 0
  let host = @htmlmixed.with_tags({
    "�x": (_, _) => {
      selected += 1
      Some(
        @htmlmixed.EmbeddedMode::new(line => {
          (_, _) => (line.text.length(), Some("custom"))
        }),
      )
    },
  })
  let raw = (host.read)(@tokenizer.Line::new("<😀x>"))
  ignore(raw(0, 0))
  assert_eq(raw(2, 3), (4, Some("tag")))
  ignore(raw(4, 4))
  assert_eq(selected, 0)
  let valid = (host.read)(@tokenizer.Line::new("<�x>"))
  ignore(valid(0, 0))
  ignore(valid(1, 1))
  ignore(valid(3, 3))
  assert_eq(selected, 1)
  let child = (host.read)(@tokenizer.Line::new("ok"))
  assert_eq(child(0, 0), (2, Some("custom")))
}

///|
test "the closing-tag matcher accepts only ranges within its text" {
  let close = @htmlmixed.Closing::named("i")
  assert_true(close.matches("</i>", 0, 4))
  for (start, limit) in [(-1, 4), (0, 5), (2, 1), (0, -1)] {
    assert_false(close.matches("</i>", start, limit))
  }
}

///|
test "embedded language selection and closing tags accept the original HTML casing" {
  for tag in ["SCRIPT", "sCrIpT"] {
    assert_true(@htmlmixed.default_tag(tag))
    assert_eq(@htmlmixed.default_mode(tag, ""), "javascript")
    let closing = @htmlmixed.Closing::named(tag)
    assert_true(closing.matches("</script>", 0, 9))
    assert_eq(closing.clip("x</ScRiPt>y"[:], 0, 11), 1)
  }
  assert_true(@htmlmixed.default_tag("StYlE"))
  assert_eq(@htmlmixed.default_mode("STYLE", ""), "css")
  assert_false(@htmlmixed.default_tag("ſcript"))
  assert_eq(@htmlmixed.default_mode("data", ""), "text/plain")
}

///|
test "embedded language selection reads the first attribute with or without whitespace" {
  for prefix in ["", " ", "\t\n"] {
    let plain = prefix + "type='text/plain'"
    assert_eq(@htmlmixed.default_mode("script", plain), "text/plain")
    assert_eq(@htmlmixed.default_mode("style", plain), "text/plain")
    assert_eq(
      @htmlmixed.default_mode(
        "script",
        prefix + "lang='babel' type='text/plain'",
      ),
      "javascript",
    )
    assert_eq(
      @htmlmixed.default_mode("script", prefix + "prototype='text/plain'"),
      "javascript",
    )
  }
}
