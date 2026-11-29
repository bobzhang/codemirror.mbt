///|
fn tokens(state : @sieve.State, line : String) -> Array[(String, String?)] {
  state
  .tokenize_line(line)
  .map(span => (line[span.start:span.end].to_owned(), span.style))
}

///|
test "Sieve keywords, atoms, tags and size units" {
  let state = @sieve.State::new()
  assert_eq(tokens(state, "if :32abc 10K 3g9 true;"), [
    ("if", Some("keyword")),
    (" ", None),
    (":32abc", Some("operator")),
    (" ", None),
    ("10K", Some("number")),
    (" ", None),
    ("3g", Some("number")),
    ("9", Some("number")),
    (" ", None),
    ("true", Some("atom")),
    (";", None),
  ])
  assert_eq(tokens(state, "IF !if #note"), [
    ("IF", None),
    (" ", None),
    ("!if", None),
    (" ", None),
    ("#note", Some("comment")),
  ])
}

///|
test "multiline text headers, dot escapes and standalone terminator" {
  let state = @sieve.State::new()
  assert_eq(tokens(state, "text:   # explain"), [
    ("text:", Some("string")),
    ("   ", None),
    ("# explain", Some("comment")),
  ])
  assert_eq(
    state.tokenize_line("😀#tail").map(t => (t.start, t.end, t.style)),
    [(0, 2, Some("string")), (2, 7, Some("comment"))],
  )
  assert_eq(tokens(state, " ."), [(" ", None), (".", Some("string"))])
  assert_eq(tokens(state, "..if"), [
    (".", Some("string")),
    (".if", Some("string")),
  ])
  assert_eq(tokens(state, ""), [])
  assert_eq(tokens(state, "."), [(".", Some("string"))])
  assert_eq(tokens(state, "stop"), [("stop", Some("keyword"))])
}

///|
test "unterminated quotes continue only on an unpaired trailing backslash" {
  let state = @sieve.State::new()
  assert_eq(tokens(state, "\"open"), [("\"open", Some("string"))])
  assert_eq(tokens(state, "if"), [("if", Some("keyword"))])
  assert_eq(tokens(state, "\"open\\"), [("\"open\\", Some("string"))])
  assert_eq(tokens(state, "  a\\\"b\"true"), [
    ("  ", None),
    ("a\\\"b\"", Some("string")),
    ("true", Some("atom")),
  ])
  assert_eq(tokens(state, "/*open*"), [("/*open*", Some("comment"))])
  assert_eq(tokens(state, "/"), [("/", Some("comment"))])
  assert_eq(tokens(state, "*/elsif"), [
    ("*/", Some("comment")),
    ("elsif", Some("keyword")),
  ])
  assert_eq(@sieve.tokenize("text:\r\n\n.\r").map(line => line.length()), [
    1, 0, 1, 0,
  ])
}
