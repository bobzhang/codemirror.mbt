///|
fn tokens(s : @textile.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Textile block layout, argument priority and phrase modifier styles" {
  let s = @textile.State::new()
  assert_eq(tokens(s, "h2(foo). Header *bold*."), [
    ("h2", Some("header header-2")),
    ("(foo)", Some("header header-2 attribute")),
    (".", Some("header header-2")),
    (" Header ", Some("header header-2")),
    ("*", Some("header strong header-2")),
    ("bold", Some("header strong header-2")),
    ("*", Some("header strong header-2")),
    (".", Some("header header-2")),
  ])
  assert_eq(tokens(s, "h2((xx). text"), [
    ("h2", Some("header header-2")),
    ("((", Some("header header-2 attribute")),
    ("xx). text", Some("header header-2")),
  ])
}

///|
test "Textile spanning layouts, blank lines, tables and nested lists" {
  let s = @textile.State::new()
  assert_eq(tokens(s, "bc.. code"), [
    ("bc", Some("atom")),
    ("..", Some("atom")),
    (" code", Some("atom")),
  ])
  assert_eq(tokens(s, ""), [])
  assert_eq(tokens(s, "next"), [("next", Some("atom"))])
  assert_eq(tokens(s, "p. done"), [("p", None), (".", None), (" done", None)])
  assert_eq(tokens(s, "## nested"), [
    ("##", Some("variable-3")),
    (" nested", Some("variable-3")),
  ])
  assert_eq(tokens(s, "|_. head |"), [
    ("|_.", Some("variable-3 operator")),
    (" head ", Some("variable-3 operator")),
    ("|", Some("variable-3 operator")),
  ])
}

///|
test "Textile link ranges and the HTML line's first-tag backreference" {
  let s = @textile.State::new()
  assert_eq(tokens(s, "<a>x</a><b>ok</a>"), [
    ("<a>x</a><b>ok</a>", Some("comment")),
  ])
  assert_eq(tokens(s, "\"Docs\":http://example"), [
    ("\"Docs\":http://example", Some("link")),
  ])
  assert_eq(tokens(s, "😀 _α_"), [
    ("😀 ", None),
    ("_", Some("em")),
    ("α", Some("em")),
    ("_", Some("em")),
  ])
  assert_eq(@textile.tokenize("x\r\n").length(), 2)
}

///|
test "Textile consumes both runs of padding before a following selector" {
  let s = @textile.State::new()
  assert_eq(tokens(s, "h2)(class).. Chapter"), [
    ("h2", Some("header header-2")),
    (")(", Some("header header-2 attribute")),
    ("class).. Chapter", Some("header header-2")),
  ])
  assert_eq(tokens(s, ""), [])
  assert_eq(tokens(s, "continued"), [("continued", None)])
  assert_eq(tokens(s, "|)(.red). body|"), [
    ("|", Some("variable-3")),
    (")(.", Some("variable-3 attribute")),
    ("red). body", Some("variable-3")),
    ("|", Some("variable-3")),
  ])
}

///|
test "closing image titles may cross a Unicode line separator" {
  let s = @textile.State::new()
  let line = "!img(title\u2028body)!"
  assert_eq(s.tokenize_line(line)[0].style, Some("string"))
  assert_eq(s.tokenize_line("@ab@c")[0].style, None)
  assert_eq(s.tokenize_line("@ab@")[0].style, Some("atom"))
}

///|
test "Textile sees a word before the fragment and honors its right edge" {
  let text = "a*b*"
  let r = @textile.State::new().raw_line_reader(
    @tokenizer.Line::new(text).segment(1, 4),
  )
  assert_eq(r(0, 0), (1, None))
  let bounded = @textile.State::new().raw_line_reader(
    @tokenizer.Line::new(" *b*").segment(1, 3),
  )
  assert_eq(bounded(0, 0), (1, None))
}

///|
test "raw Textile phrase searches distinguish equal-length views" {
  let source = "*ab\n*a*"
  let state = @textile.State::new()
  assert_eq(state.read_code_unit(source[:3], 0, true), (1, None))
  assert_eq(state.read_code_unit(source[4:], 0, true), (1, Some("strong")))
}
