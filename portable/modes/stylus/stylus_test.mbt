///|
fn words(s : @stylus.State, line : String) -> Array[(String, String?)] {
  s
  .tokenize_line(line, tab_size=4)
  .filter_map(t => {
    let token = line[t.start:t.end].to_owned()
    if token.trim().is_empty() {
      None
    } else {
      Some((token, t.style))
    }
  })
}

///|
test "raw Stylus lookahead stays relative to each view" {
  let source = "💡div   !div   ]"
  let state = @stylus.State::new()
  for (line, expected) in [(source[2:9], "tag"), (source[9:], "atom")] {
    let (end, style) = state.read_code_unit(line, 0, 0, 0, () => 0, (a, b) => {
      line[a:b].to_owned()
    })
    assert_eq((end, style), (3, Some(expected)))
  }
}

///|
test "Stylus distinguishes colors from selectors and retains nested property state" {
  let s = @stylus.State::new()
  assert_eq(words(s, "body"), [("body", Some("tag"))])
  assert_eq(words(s, "  background-color #fff"), [
    ("background-color", Some("property")),
    ("#fff", Some("atom")),
  ])
  assert_eq(words(s, "  &:hover"), [
    ("&", Some("variable-3")),
    (":", None),
    ("hover", Some("variable-3")),
  ])
  assert_eq(words(s, "    color red"), [
    ("color", Some("property")),
    ("red", Some("keyword")),
  ])
  let colors = words(
    @stylus.State::new(),
    "color = #01234567 #ffff #abcd-xx #abcd_",
  )
  assert_true(colors.contains(("#01234567", Some("atom"))))
  assert_true(colors.contains(("#abcd-xx", Some("builtin"))))
  assert_true(colors.contains(("#abcd_", Some("builtin"))))
}

///|
test "Stylus mixins, word operators and comments carry their lexical state" {
  let s = @stylus.State::new()
  assert_eq(words(s, "+button(foo)"), [
    ("+button", Some("keyword")),
    ("(", None),
    ("foo", Some("variable-2")),
    (")", None),
  ])
  assert_true(
    words(s, "  if unless abc").contains(("if unless", Some("operator"))),
  )
  assert_true(words(s, "x is not y").contains(("is not", Some("operator"))))
  assert_eq(words(s, "/* open"), [("/* open", Some("comment"))])
  assert_eq(words(s, "  */"), [("  */", Some("comment"))])
}

///|
test "Stylus keeps Unicode scalars intact before ordinary ASCII tokens" {
  let line = "😀abc"
  let spans = @stylus.tokenize(line + "\r\n")[0]
  assert_eq(spans[0].start, 0)
  assert_eq(spans[0].end, 2)
  assert_eq(spans[1].end, 5)
}

///|
test "CSS override names are recognized in property and value dictionaries" {
  let s = @stylus.State::new()
  ignore(words(s, "body"))
  assert_true(
    words(s, "    font-language-override normal").contains(
      ("font-language-override", Some("property")),
    ),
  )
  assert_true(
    words(s, "    unicode-bidi bidi-override").contains(
      ("bidi-override", Some("atom")),
    ),
  )
}

///|
test "continued comments retain leading whitespace in their span" {
  let s = @stylus.State::new()
  ignore(words(s, "/* open"))
  let spaces = " ".repeat(4096)
  let line = spaces + "*/" + spaces
  let spans = s.tokenize_line(line)
  assert_eq(spans[0], { start: 0, end: 4098, style: Some("comment"), })
  assert_eq(spans.last().unwrap().end, line.length())
}

///|
test "attribute bracket matching uses the exact tag spelling and accepts a prefix" {
  assert_eq(words(@stylus.State::new(), "p [pre]")[0], ("p", Some("atom")))
  assert_eq(words(@stylus.State::new(), "P [pre]")[0], ("P", Some("tag")))
}

///|
test "raw token slices preserve signed and split-scalar editor classification" {
  let read = @stylus.State::new().raw_line_reader(@tokenizer.Line::new("if"))
  assert_eq(read(-1, 0), (2, Some("variable-2")))
}

///|
test "a held start can read the token prefix before a fragment" {
  let state = @stylus.State::new()
  let read = state.raw_line_reader(@tokenizer.Line::new("if").segment(1, 2))
  assert_eq(read(-1, 0), (1, Some("keyword")))
}

///|
test "a fragment following a Stylus assignment retains the physical first word" {
  let s = @stylus.State::new()
  let read = s.raw_line_reader(@tokenizer.Line::new("x = a").segment(4, 5))
  assert_eq(read(0, 0), (1, Some("variable-2")))
}

///|
test "a Stylus bracket word becomes an attribute at its visible match end" {
  for (text, start, hit) in [("div x [  divx", 0, 12), ("div   ] xx", 0, 7)] {
    let full = @tokenizer.Line::new(text)
    let state = @stylus.State::new()
    for right in [3, hit - 1, hit, text.length(), hit - 1, 3] {
      let read = state.raw_line_reader(full.segment(start, right))
      assert_eq(
        read(0, 0).1,
        Some(if right >= hit { "atom" } else { "tag" }),
        msg=text + right.to_string(),
      )
    }
  }
}
