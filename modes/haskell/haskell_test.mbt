///|
fn tokens(state : @haskell.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "qualified names, reserved words, numerical prefixes and operator boundaries" {
  let s = @haskell.State::new()
  assert_eq(tokens(s, "Data.Tree:-> map .."), [
    ("Data.", Some("qualifier")),
    ("Tree", Some("variable-2")),
    (":->", Some("variable-2")),
    (" ", None),
    ("map", Some("builtin")),
    (" ", None),
    ("..", Some("keyword")),
  ])
  assert_eq(tokens(s, "0xG 0o78 0.3e- --+"), [
    ("0x", Some("integer")),
    ("G", Some("variable-2")),
    (" ", None),
    ("0o7", Some("number")),
    ("8", Some("number")),
    (" ", None),
    ("0.3e-", Some("number")),
    (" ", None),
    ("--+", Some("variable")),
  ])
  assert_eq(tokens(s, "-- hello"), [("-- hello", Some("comment"))])
}

///|
test "nested pragmas, comments and backslash string gaps survive physical lines" {
  let state = @haskell.State::new()
  assert_eq(tokens(state, "{-# pragma {- nested"), [
    ("{-# pragma {- nested", Some("meta")),
  ])
  assert_eq(tokens(state, "-} still"), [("-} still", Some("meta"))])
  assert_eq(tokens(state, "#-} if")[2], ("if", Some("keyword")))
  assert_eq(tokens(state, "\"gap\\"), [("\"gap\\", Some("string"))])
  assert_eq(tokens(state, "\\end\""), [("\\end\"", Some("string"))])
  assert_eq(tokens(state, "\"gap\\ "), [("\"gap\\ ", Some("string"))])
  assert_eq(tokens(state, "Xwhere"), [
    ("X", Some("error")),
    ("where", Some("keyword")),
  ])
}

///|
test "custom token styles apply after scanning and are fixed when the state is created" {
  let words = { "-- x": "note", " ": "space", "where": "special" }
  let s = @haskell.State::new(override_keywords=words)
  words["where"] = "other"
  assert_eq(tokens(s, "where -- x"), [
    ("where", Some("special")),
    (" ", Some("space")),
    ("-- x", Some("note")),
  ])
}

///|
test "character literals and fallback spans use full Unicode scalars" {
  let l = @haskell.tokenize("'𠮷'\r\n\r😀foo\n")
  assert_eq(l[0], [{ start: 0, end: 4, style: Some("string"), }])
  assert_eq(l[1], [])
  assert_eq(l[2], [
    { start: 0, end: 2, style: Some("error"), },
    { start: 2, end: 5, style: Some("variable"), },
  ])
  assert_eq(l[3], [])
}
