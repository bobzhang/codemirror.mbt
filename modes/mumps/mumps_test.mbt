///|
fn tokens(line : String) -> Array[(String, String?)] {
  @mumps.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "labels, commands, postconditions and intrinsic word boundaries" {
  assert_eq(tokens("lab(x) SET:ok x=$LENGTH(y)"), [
    ("lab", Some("tag")),
    ("(", Some("bracket")),
    ("x", Some("variable")),
    (")", Some("bracket")),
    (" ", Some("error")),
    ("SET", Some("variable-2")),
    (":", None),
    ("ok", Some("variable")),
    (" ", Some("error")),
    ("x", Some("variable")),
    ("=", Some("operator")),
    ("$LENGTH", Some("builtin")),
    ("(", Some("bracket")),
    ("y", Some("variable")),
    (")", Some("bracket")),
  ])
  assert_eq(tokens(" SET_x"), [
    (" ", Some("error")),
    ("SET", Some("variable")),
    ("_", Some("operator")),
    ("x", Some("variable-2")),
  ])
}

///|
test "preserve upstream token boundaries for operators, quotes, and signed exponents" {
  assert_eq(tokens(" -1.2E+3'=A(][]"), [
    (" ", Some("error")),
    ("-1.2E+3", Some("number")),
    ("'=", Some("operator")),
    ("A", Some("variable")),
    ("(]", Some("operator")),
    ("[]", Some("operator")),
  ])
  assert_eq(tokens(" \"a\";𠮷"), [
    (" ", Some("error")),
    ("\"", Some("string")),
    ("a", Some("variable")),
    ("\"", Some("string")),
    (";𠮷", Some("comment")),
  ])
}

///|
test "labels restart on each line and unstyled input keeps scalar boundaries" {
  let lines = @mumps.tokenize(" SET x=1\r\n😀\r")
  assert_eq(lines[1], [{ start: 0, end: 2, style: Some("tag"), }])
  assert_eq(lines[2], [])
}
