///|
fn tokens(s : @factor.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "defining words queue captures and enter the stack notation phase immediately" {
  let s = @factor.State::new()
  assert_eq(tokens(s, ":  f ( x -- y ) ;"), [
    (":", Some("keyword")),
    ("  ", None),
    ("f", Some("def")),
    (" ", None),
    ("(", Some("bracket")),
    (" ", None),
    ("x", Some("meta")),
    (" ", None),
    ("--", Some("bracket")),
    (" ", None),
    ("y", Some("meta")),
    (" ", None),
    (")", Some("bracket")),
    (" ", None),
    (";", Some("keyword")),
  ])
  assert_eq(tokens(s, "M: 𝔽 dup"), [
    ("M:", Some("keyword")),
    (" ", None),
    ("𝔽", Some("def")),
    (" ", None),
    ("dup", Some("tag")),
  ])
  assert_eq(tokens(s, "USE: abc"), [
    ("USE:", Some("keyword")),
    (" ", None),
    ("abc", Some("tag")),
  ])
  assert_eq(tokens(s, "USING:x ;next"), [
    ("USING:", Some("keyword")),
    ("x", Some("tag")),
    (" ", None),
    (";", Some("keyword")),
    ("next", Some("variable")),
  ])
}

///|
test "ordered numeric and word rules retain their exact UTF-16 boundaries" {
  let s = @factor.State::new()
  assert_eq(tokens(s, "3 4  0xb, 0b1, 0o7! 42"), [
    ("3 4", Some("number")),
    ("  ", None),
    ("0xb,", Some("number")),
    (" ", None),
    ("0b1,", Some("number")),
    (" ", None),
    ("0o7", Some("number")),
    ("! 42", Some("comment")),
  ])
  assert_eq(tokens(s, "42"), [("42", Some("variable"))])
  assert_eq(tokens(s, "2😀  x[ <a> > ++"), [
    ("2😀", Some("variable")),
    ("  ", None),
    ("x[", Some("keyword")),
    (" ", None),
    ("<a>", Some("builtin")),
    (" ", None),
    (">", Some("keyword")),
    (" ", None),
    ("++", Some("variable")),
  ])
}

///|
test "quoted strings, escape rules and all three string phases resume across lines" {
  let s = @factor.State::new()
  assert_eq(tokens(s, "W\"foo\\\"bar"), [
    ("W\"", Some("string")),
    ("foo\\\"bar", Some("string")),
  ])
  assert_eq(tokens(s, "😀\" tail"), [
    ("😀\"", Some("string")),
    (" ", None),
    ("tail", Some("variable")),
  ])
  assert_eq(tokens(s, "STRING: ;"), [
    ("STRING:", Some("keyword")),
    (" ", None),
    (";", Some("keyword")),
  ])
  assert_eq(tokens(s, "\"\"\"open"), [
    ("\"\"\"", Some("string")),
    ("open", Some("string")),
  ])
  assert_eq(tokens(s, "\u2028"), [("\u2028", Some("string"))])
  assert_eq(tokens(s, " end\"\"\""), [(" end\"\"\"", Some("string"))])
  assert_eq(@factor.tokenize("a\r\n\rb\n").map(l => l.length()), [1, 0, 1, 0])
}
