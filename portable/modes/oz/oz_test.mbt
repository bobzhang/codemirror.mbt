///|
fn tokens(s : @oz.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Oz signatures yield advancing standalone spans and maintain indentation" {
  let s = @oz.State::new(indent_unit=3)
  assert_eq(tokens(s, "class Bad"), [
    ("class", Some("keyword")),
    (" ", None),
    ("Bad", Some("variable-3")),
  ])
  assert_eq(s.indentation("meth"), 3)
  assert_eq(tokens(s, "meth go"), [
    ("meth", Some("keyword")),
    (" ", None),
    ("go", Some("def")),
  ])
  assert_eq(s.indentation(" [] tail"), 3)
  assert_eq(tokens(s, "proc {$ X}"), [
    ("proc", Some("keyword")),
    (" ", None),
    ("{", Some("bracket")),
    ("$", Some("def")),
    (" ", None),
    ("X", Some("variable")),
    ("}", Some("bracket")),
  ])
  assert_eq(tokens(s, "class 😀abc"), [
    ("class", Some("keyword")),
    (" ", None),
    ("😀", Some("variable")),
    ("abc", Some("variable")),
  ])
}

///|
test "Oz numbers, multiline comments and escaped string continuations" {
  let s = @oz.State::new()
  assert_eq(tokens(s, "~0x1 2e~3 3.0e-1"), [
    ("~0x1", Some("number")),
    (" ", None),
    ("2e~3", Some("number")),
    (" ", None),
    ("3.0", Some("number")),
    ("e", Some("variable")),
    ("-", Some("operator")),
    ("1", Some("number")),
  ])
  assert_eq(tokens(s, "/* open"), [("/* open", Some("comment"))])
  assert_eq(tokens(s, "*/ \"start\\"), [
    ("*/", Some("comment")),
    (" ", None),
    ("\"start\\", Some("string")),
  ])
  assert_eq(tokens(s, "😀\""), [("😀\"", Some("string"))])
  assert_eq(@oz.tokenize("𠮷\r\n").length(), 2)
}
