///|
fn tokens(s : @shell.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "shell commands, assignments, digits, escaped scalars, and options" {
  let s = @shell.State::new()
  assert_eq(tokens(s, "#!/bin/sh"), [("#!/bin/sh", Some("meta"))])
  assert_eq(tokens(s, "v=42 echo -n \\😀"), [
    ("v", Some("def")),
    ("=", Some("operator")),
    ("42", Some("number")),
    (" ", None),
    ("echo", Some("builtin")),
    (" ", None),
    ("-n", Some("attribute")),
    (" ", None),
    ("\\😀", None),
  ])
}

///|
test "quoted substitutions skip empty callbacks and keep their outer quote" {
  let s = @shell.State::new()
  assert_eq(tokens(s, "\"head"), [("\"head", Some("string"))])
  assert_eq(tokens(s, "$x end\""), [
    ("$x", Some("def")),
    (" end\"", Some("string")),
  ])
  assert_eq(tokens(s, "$((a))"), [
    ("$((a)", Some("quote")),
    (")", Some("quote")),
  ])
}

///|
test "here-documents use exact lines and preserve their quoted delimiter" {
  let s = @shell.State::new()
  assert_eq(tokens(s, "<<- 'Ω'"), [("<<- 'Ω'", Some("string-2"))])
  assert_eq(tokens(s, ""), [])
  assert_eq(tokens(s, " Ω"), [(" Ω", Some("string-2"))])
  assert_eq(tokens(s, "Ω"), [("Ω", Some("string-2"))])
  assert_eq(tokens(s, "true"), [("true", Some("atom"))])
}

///|
test "shell variables preserve the style of ASCII after a supplementary character" {
  let s = @shell.State::new()
  assert_eq(tokens(s, "\"$😀foo\""), [
    ("\"", Some("string")),
    ("$😀", Some("def")),
    ("foo\"", Some("string")),
  ])
  assert_eq(tokens(s, "$(echo $😀foo)"), [
    ("$(echo ", Some("quote")),
    ("$😀", Some("def")),
    ("foo)", Some("quote")),
  ])
  assert_eq(tokens(s, "$😀foo"), [("$😀", Some("def")), ("foo", None)])
  assert_eq(tokens(s, "😀x=1"), [
    ("😀", None),
    ("x", Some("def")),
    ("=", Some("operator")),
    ("1", Some("number")),
  ])
}
