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

///|
test "an unknown closing tag keeps its error and every trailing space" {
  for n in [512, 1024, 2048] {
    let line = "{/" + "z".repeat(n) + " ".repeat(n) + "}"
    let tokens = @soy.State::new().tokenize_line(line)
    assert_eq(tokens.length(), n + 2)
    assert_eq(tokens[0].style, Some("error keyword"))
    assert_eq(tokens[0].end, n + 2)
    assert_eq(tokens.last().unwrap().style, Some("keyword"))
    assert_eq(tokens.last().unwrap().end, line.length())
  }
}

///|
test "equal consecutive lines get separate Soy lookahead" {
  let line = "<i>x</i>".repeat(512)
  let lines = @soy.tokenize(line + "\n" + line)
  assert_eq(lines.length(), 2)
  assert_eq(lines[0], lines[1])
  assert_eq(lines[1].last().unwrap().end, line.length())
}

///|
test "a closing bracket can unwind arbitrarily deep Soy record types" {
  for depth in [5, 6, 10, 24] {
    let state = @soy.State::new()
    ignore(
      state.tokenize_line("{@param x: " + "[f: ".repeat(depth) + "string],"),
    )
    let next = "next: string" + "]".repeat(depth - 1) + "}"
    let tokens = styled(state, next)
    assert_false(
      tokens.any(t => t.1 == Some("property") || t.1 == Some("type")),
      msg=depth.to_string(),
    )
    assert_eq(tokens.map(t => t.0).join(""), next)
  }
}

///|
test "JavaScript blocks share lexical history only within their Soy document" {
  let source = "  \\u0061();"
  let one = ["{template .one kind=\"js\"}", "  var {$ij.name}", "{/template}"]
  let two = "{template .two kind=\"js\"}"
  let state = @soy.State::new()
  for line in one {
    ignore(state.tokenize_line(line))
  }
  ignore(state.tokenize_line(two))
  assert_true(styled(state, source).contains(("u0061", Some("def"))))
  let full = one.join("\n") + "\n" + two + "\n" + source + "\n{/template}"
  assert_true(
    @soy.tokenize(full)[4].contains({ start: 3, end: 8, style: Some("def"), }),
  )
  let other = @soy.State::new()
  ignore(other.tokenize_line(two))
  assert_true(styled(other, source).contains(("u0061", Some("variable"))))
}

///|
test "Soy lookahead reuses only identical input and honors new delimiters" {
  let model = @soy.Model::new({
    indent_unit: 2,
    child: kind => kind,
    indent: (_, _, _) => None,
  })
  fn read(line : String, lookahead : @soy.Lookahead) {
    model.read_token(lookahead, 0, 0, 0, (a, b) => line[a:b].to_owned(), (
      _,
      _,
      end,
      _,
    ) => (end, Some("child")))
  }
  let text = "abcdef"
  let first = @soy.Lookahead::new(text)
  assert_eq(read(text, first), (6, Some("child")))
  assert_true(physical_equal(first, @soy.Lookahead::new(text, reuse=first)))
  let equal_text = ["abc", "def"].join("")
  let equal = @soy.Lookahead::new(equal_text, reuse=first)
  assert_eq(read(equal_text, equal), (6, Some("child")))
  let changed = @soy.Lookahead::new("a{nil}", reuse=equal)
  assert_eq(read("a{nil}", changed), (1, Some("child")))
  assert_eq(read("abcdef", first), (6, Some("child")))
}
