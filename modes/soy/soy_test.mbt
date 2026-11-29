///|
fn styled(state : @soy.State, line : String) -> Array[(String, String?)] {
  state
  .tokenize_line(line, tab_size=4)
  .map(span => (line[span.start:span.end].to_owned(), span.style))
}

///|
test "template variables keep their scope in expressions and HTML attributes" {
  let state = @soy.State::new()
  assert_true(
    styled(state, "{template .card}").contains((".card", Some("def"))),
  )
  assert_true(
    styled(state, "  {let $name: 'hello' /}").contains(("$name", Some("def"))),
  )
  let html = styled(state, "  <b title=\"{$name}\">😀</b>")
  assert_true(html.contains(("title", Some("attribute"))))
  assert_true(html.contains(("$name", Some("variable-2"))))
  assert_true(html.contains(("😀", None)))
  assert_eq(state.indent("{/template}"), Some(0))
  ignore(styled(state, "{/template}"))
  assert_true(
    styled(state, "{$name}").contains(("$name", Some("variable-2 error"))),
  )
}

///|
test "literal blocks delegate braces to the selected language until the closing tag" {
  let state = @soy.State::new()
  ignore(styled(state, "{template .colors kind=\"css\"}"))
  let css = styled(state, "{literal}a{color: red}{/literal}")
  assert_true(css.contains(("color", Some("property"))))
  assert_true(css.contains(("{/literal", Some("keyword"))))
  ignore(styled(state, "{/template}"))
  assert_eq(@soy.tokenize("😀\r\n\r").length(), 3)
}

///|
test "JavaScript and plain-text blocks stop at a Soy expression, then resume" {
  let state = @soy.State::new()
  ignore(styled(state, "{template .app kind=\"js\"}"))
  let js = styled(state, "const x = {$ij.x};")
  assert_true(js.contains(("const", Some("keyword"))))
  assert_true(js.contains(("$ij", Some("variable-2"))))
  ignore(styled(state, "{/template}"))
  ignore(styled(state, "{template .text kind=\"text\"}"))
  let plain = styled(state, "<b>😀</b>{$ij}")
  assert_true(plain.contains(("<b>😀</b>", None)))
  assert_true(plain.contains(("$ij", Some("variable-2"))))
}

///|
test "JavaScript arrow lookbehind sees the physical prefix before a Soy tag" {
  for
    (open, closing) in [
      ("{template .code kind=\"js\"}", ""),
      ("<script>", "</script>"),
    ] {
    let s = @soy.State::new()
    ignore(s.tokenize_line(open))
    ignore(s.tokenize_line("a =>"))
    let xs = styled(s, "{sp}x=>x" + closing).filter(xs => xs.0 == "x")
    assert_eq(xs, [("x", Some("variable")), ("x", Some("variable"))])
  }
}

///|
test "interleaved template islands retain their positions on a long HTML line" {
  let s = @soy.State::new()
  let line = "<b>x</b>{sp}".repeat(256)
  let spans = s.tokenize_line(line)
  assert_eq(spans.filter(t => t.style == Some("tag")).length(), 512)
  assert_eq(spans.last().unwrap().end, line.length())
}

///|
test "short XML lines retain the enclosing Soy indentation beyond EOL" {
  let s = @soy.State::new()
  for line in ["{template .a}", "{if 1}", "<x"] {
    ignore(s.tokenize_line(line))
  }
  assert_eq(s.indent("attr"), Some(4))
  let neg = @soy.State::new()
  ignore(neg.tokenize_line("</>"))
  assert_eq(neg.indent("attr"), Some(-2))
  ignore(neg.tokenize_line("<x"))
  assert_eq(neg.indent("attr"), Some(4))
}

///|
test "a literal HTML script can look through a closing tag inside a JavaScript comment" {
  let s = @soy.State::new()
  let line = "{literal}<script>async /*</script>*/ f{/literal}"
  assert_true(styled(s, line).contains(("async", Some("keyword"))))
}

///|
test "a hidden prefix in CSS keeps its visual column through tabs and short lines" {
  for (line, expected) in [("a{", 2), ("\ta{", 3)] {
    let s = @soy.State::new()
    for source in ["{template .a kind=\"css\"}", "{literal}", line] {
      ignore(s.tokenize_line(source, tab_size=4))
    }
    assert_eq(s.indent("color: red"), Some(expected))
  }
}

///|
test "hidden Soy columns exclude tabs after the actual child line end" {
  let s = @soy.State::new()
  for line in ["{template .a}", "{if 1}", "<x{\t$ij}"] {
    ignore(s.tokenize_line(line, tab_size=8))
  }
  assert_eq(s.indent("attr"), Some(4))
}

///|
test "separate CSS content blocks reuse mode callbacks and fresh parser contexts" {
  let s = @soy.State::new()
  for
    line in [
      "{template .a kind=\"css\"}", "a", "{/template}", "{template .b kind=\"css\"}",
    ] {
    ignore(s.tokenize_line(line))
  }
  let tokens = styled(s, "-widget")
  assert_true(tokens.contains(("-", Some("tag"))))
}

///|
test "spaces before a Soy expression preserve each callback unless they introduce a comment" {
  let line = "{if" + " ".repeat(4096) + "true}"
  let tokens = @soy.State::new().tokenize_line(line)
  assert_eq(tokens[tokens.length() - 2].style, Some("atom"))
  assert_eq(
    tokens[tokens.length() - 3].end - tokens[tokens.length() - 3].start,
    1,
  )
  let comment = @soy.State::new().tokenize_line("{if   // note")
  assert_eq(comment.last().unwrap().start, 3)
  assert_eq(comment.last().unwrap().style, Some("comment"))
}

///|
test "component closing tags reuse the same bounded HTML text" {
  let line = "x</>".repeat(1024) + "{sp}"
  let tokens = @soy.State::new().tokenize_line(line)
  assert_eq(tokens.last().unwrap().end, line.length())
  assert_eq(tokens.filter(t => line[t.start:t.end] == "x").length(), 1024)
  let source = @tokenizer.Line::new(line).segment(0, line.length() - 4)
  let shifted = source.segment_with_start(0, source.text.length(), 3)
  assert_true(physical_equal(source.text, shifted.text))
}

///|
test "compact conditional expressions preserve individual booleans and operators" {
  let n = 512
  let source = "{if " + "true?".repeat(n) + "true" + ":false".repeat(n) + "}"
  let tokens = styled(@soy.State::new(), source)
  assert_eq(tokens.filter(t => t.0 == "true").length(), n + 1)
  assert_eq(tokens.filter(t => t.0 == "false").length(), n)
  assert_eq(tokens.filter(t => t.0 == "?").length(), n)
}
