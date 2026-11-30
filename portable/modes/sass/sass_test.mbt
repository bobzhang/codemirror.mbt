///|
fn words(st : @sass.State, line : String) -> Array[(String, String)] {
  st
  .tokenize_line(line)
  .filter_map(t => t.style.map(k => (line[t.start:t.end].to_owned(), k)))
}

///|
test "selectors, CSS word groups, variables and unit boundaries" {
  let st = @sass.State::new()
  assert_eq(words(st, ".panel"), [(".panel", "qualifier")])
  assert_eq(words(st, "color: red"), [
    ("color", "property"),
    (":", "operator"),
    ("red", "keyword"),
  ])
  assert_eq(words(st, "width: -2.5em"), [
    ("width", "property"),
    (":", "operator"),
    ("-2.5", "number"),
    ("em", "unit"),
  ])
  assert_eq(words(st, "display: block"), [
    ("display", "property"),
    (":", "operator"),
    ("block", "atom"),
  ])
  assert_eq(words(st, "font:"), [("font", "property"), (":", "operator")])
  assert_eq(words(st, "  size: 10px"), [
    ("size", "property"),
    (":", "operator"),
    ("10", "number"),
    ("px", "unit"),
  ])
  assert_eq(words(st, "$my-var"), [("$my-var", "variable-2")])
}

///|
test "tab columns govern continuation comments and hidden string phases survive lines" {
  let st = @sass.State::new()
  ignore(st.tokenize_line("  // open", tab_size=4))
  assert_eq(st.tokenize_line("\tbody", tab_size=4)[0].style, Some("comment"))
  assert_eq(words(st, ".a"), [(".a", "qualifier")])
  ignore(st.tokenize_line("content: \"open"))
  let spans = st.tokenize_line("😀#{$name}\"")
  assert_eq(
    (spans[0].start, spans[0].end, spans[0].style),
    (0, 2, Some("string")),
  )
  assert_eq(spans[1].style, Some("operator"))
  assert_eq(spans[2].style, Some("variable-2"))
  assert_eq(spans.last().unwrap().style, Some("string"))
  assert_eq(@sass.tokenize("a\r\n\rb").length(), 3)
}

///|
test "raw Sass comment ends are relative to the supplied view" {
  let text = "😀/*x*/next"
  for line in [text[2:], "/*x*/next"[:]] {
    let state = @sass.State::new()
    let result = state.read_token(line, 0, 0, 0, () => 0, (a, b) => {
      line[a:b].to_owned().to_lower()
    })
    assert_eq(result, (5, Some("comment")))
  }
}

///|
test "rewound Sass tokens cannot dedent from before the supplied view" {
  for line in ["}x"[1:], "x"[:]] {
    let state = @sass.State::new()
    ignore(state.tokenize_line(".panel"))
    assert_eq(state.indentation(), Some(2))
    ignore(state.read_token(line, -1, -1, 0, () => 0, (_, _) => ""))
    assert_eq(state.indentation(), Some(2))
  }
}

///|
test "unquoted URL zero-width transition and trailing whitespace" {
  let st = @sass.State::new()
  assert_eq(words(st, "url( abc)"), [
    ("url", "atom"),
    ("( ", "operator"),
    ("a", "string"),
    ("b", "string"),
    ("c", "string"),
    (")", "operator"),
  ])
  assert_eq(words(st, "color:   "), [("color", "property"), (":", "operator")])
  assert_eq(words(st, "p::before"), [
    ("p", "property"),
    (":", "operator"),
    (":", "operator"),
    ("before", "tag"),
  ])
}

///|
test "long interior value whitespace precedes a value and true trailing whitespace" {
  let st = @sass.State::new()
  let gap = " ".repeat(16384)
  let line = "width:" + gap + "1px "
  let tokens = st.tokenize_line(line)
  assert_eq(tokens.length(), gap.length() + 5)
  assert_eq(tokens[tokens.length() - 3].style, Some("number"))
  assert_eq(tokens[tokens.length() - 2].style, Some("unit"))
  assert_eq(tokens.last().unwrap().end, line.length())
}

///|
test "raw token slices preserve signed and split-scalar editor classification" {
  let read = @sass.State::new().raw_line_reader(
    @tokenizer.Line::new("color: red"),
  )
  assert_eq(read(-1, 0), (5, Some("tag")))
}

///|
test "a held start can read the token prefix before a fragment" {
  let state = @sass.State::new()
  let read = state.raw_line_reader(
    @tokenizer.Line::new("color: red").segment(1, 10),
  )
  assert_eq(read(-1, 0), (4, Some("property")))
}

///|
test "an escape before the visible Sass fragment keeps its string open" {
  let s = @sass.State::new()
  ignore(s.tokenize_line("\""))
  let text = "\\\"if"
  let read = s.raw_line_reader(@tokenizer.Line::new(text).segment(1, 4))
  assert_eq(read(0, 0).1, Some("string"))
  assert_eq(s.tokenize_line("if")[0].style, Some("string"))
}
