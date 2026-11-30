///|
fn tokens(line : String) -> Array[(String, String?)] {
  @cypher.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "word priorities, labels, numbers, and operator runs" {
  assert_eq(tokens("MATCH all NoDe n:two-three 12 >= 😀x"), [
    ("MATCH", Some("keyword")),
    (" ", None),
    ("all", Some("def")),
    (" ", None),
    ("NoDe", Some("builtin")),
    (" ", None),
    ("n:two-three", Some("atom")),
    (" ", None),
    ("12", Some("variable")),
    (" ", None),
    (">=", None),
    (" ", None),
    ("😀x", Some("variable")),
  ])
}

///|
test "unclosed quotes keep their original boundaries and quoted backslashes are ordinary" {
  assert_eq(tokens("'a"), [("'", Some("string")), ("a", Some("variable"))])
  assert_eq(tokens("'\\'//😀"), [
    ("'\\'", Some("string")),
    ("//😀", Some("comment")),
  ])
  assert_eq(tokens("Keys"), [("Keys", Some("variable"))])
}
