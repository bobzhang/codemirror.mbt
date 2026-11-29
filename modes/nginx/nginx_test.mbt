///|
fn tokens(state : @nginx.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "directive precedence and punctuation consumed after an unknown word" {
  let state = @nginx.State::new()
  assert_eq(tokens(state, "server http break include"), [
    ("server", Some("variable-2")),
    (" ", None),
    ("http", Some("variable-2")),
    (" ", None),
    ("break", Some("keyword")),
    (" ", None),
    ("include", Some("string-2")),
  ])
  assert_eq(tokens(state, "foo; x#rest"), [
    ("foo;", None),
    (" ", None),
    ("x#rest", Some("comment")),
  ])
  assert_eq(tokens(state, "@media{ item"), [
    ("@media", Some("meta")),
    ("{", None),
    (" ", None),
    ("item", Some("tag")),
  ])
}

///|
test "supplementary scalar preserves rule transitions and subsequent ASCII styling" {
  let state = @nginx.State::new()
  assert_eq(
    state.tokenize_line("{ 😀if").map(t => (t.start, t.end, t.style)),
    [
      (0, 1, None),
      (1, 2, None),
      (2, 4, Some("variable")),
      (4, 6, Some("number")),
    ],
  )
  assert_eq(tokens(state, "; }"), [(";", None), (" ", None), ("}", None)])
}

///|
test "comments and quoted strings retain only the upstream continuation state" {
  let state = @nginx.State::new()
  assert_eq(tokens(state, "/*open*"), [("/*open*", Some("comment"))])
  assert_eq(tokens(state, "/"), [("/", Some("comment"))])
  assert_eq(tokens(state, "*/<! --"), [
    ("*/", Some("comment")),
    ("<! --", Some("comment")),
  ])
  assert_eq(tokens(state, "   > hi-->"), [
    ("   ", None),
    ("> hi-->", Some("comment")),
  ])
  assert_eq(tokens(state, "'abc\\"), [("'abc\\", Some("string"))])
  assert_eq(tokens(state, "  𐐀'"), [("  ", None), ("𐐀'", Some("string"))])
  assert_eq(tokens(state, "'open"), [("'open", Some("string"))])
  assert_eq(tokens(state, "root"), [("root", Some("string-2"))])
  assert_eq(@nginx.tokenize("/*\r\n\r*/\r").map(line => line.length()), [
    1, 0, 1, 0,
  ])
}
