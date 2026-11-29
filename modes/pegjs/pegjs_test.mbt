///|
fn tokens(s : @pegjs.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "PEG grammar actions use JavaScript scope and return to grammar identifiers" {
  let s = @pegjs.State::new()
  assert_eq(tokens(s, "rule=x:part{"), [
    ("rule", Some("variable-2")),
    ("=", None),
    ("x", Some("variable")),
    (":", None),
    ("part", Some("variable-2")),
    ("{", None),
  ])
  assert_eq(tokens(s, "let x=2;"), [
    ("let", Some("keyword")),
    (" ", None),
    ("x", Some("def")),
    ("=", Some("operator")),
    ("2", Some("number")),
    (";", None),
  ])
  assert_eq(tokens(s, "return {v:x};}next"), [
    ("return", Some("keyword")),
    (" ", None),
    ("{", None),
    ("v", Some("property")),
    (":", None),
    ("x", Some("variable-2")),
    ("}", None),
    (";", None),
    ("}", None),
    ("next", Some("variable-2")),
  ])
}

///|
test "PEG classes, Unicode ranges and quote escapes" {
  let s = @pegjs.State::new()
  assert_eq(tokens(s, "[] [a\\]z]"), [
    ("[", Some("bracket")),
    ("]", Some("bracket")),
    (" ", None),
    ("[", Some("bracket")),
    ("a\\]z", None),
    ("]", Some("bracket")),
  ])
  assert_eq(tokens(s, "😀x"), [("😀", None), ("x", Some("variable-2"))])
  assert_eq(tokens(s, "'😀\\'x'"), [("'😀\\'x'", Some("property string"))])
  assert_eq(@pegjs.tokenize("a\r\n").length(), 2)
}

///|
test "PEG literals and comments advance past Unicode line separators" {
  let s = @pegjs.State::new()
  assert_eq(tokens(s, "\"\u2028ok\" x"), [
    ("\"\u2028ok\"", Some("property string")),
    (" ", None),
    ("x", Some("variable-2")),
  ])
  assert_eq(tokens(s, "/*\u2029comment*/ x"), [
    ("/*\u2029comment*/", Some("comment")),
    (" ", None),
    ("x", Some("variable-2")),
  ])
}
