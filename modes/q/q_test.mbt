///|
fn tokens(s : @q.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "q temporal precision, typed numerics, and one invalid following unit" {
  let s = @q.State::new()
  assert_eq(tokens(s, "2001.02m 2001.02.03D 1D 1D09 12:34 1t 0W 01b 19h 0x"), [
    ("2001.02m", Some("temporal")),
    (" ", Some("whitespace")),
    ("2001.02.03D", Some("temporal")),
    (" ", Some("whitespace")),
    ("1D", Some("error")),
    (" ", Some("whitespace")),
    ("1D09", Some("temporal")),
    (" ", Some("whitespace")),
    ("12:34", Some("temporal")),
    (" ", Some("whitespace")),
    ("1t", Some("temporal")),
    (" ", Some("whitespace")),
    ("0W", Some("number")),
    (" ", Some("whitespace")),
    ("01b", Some("number")),
    (" ", Some("whitespace")),
    ("19h", Some("number")),
    (" ", Some("whitespace")),
    ("0x", Some("number")),
  ])
  assert_eq(tokens(s, "1😀 t"), [
    ("1😀", Some("error")),
    (" ", Some("whitespace")),
    ("t", Some("variable")),
  ])
}

///|
test "q line, block and permanent comments retain their distinct rules" {
  let s = @q.State::new()
  assert_eq(tokens(s, "  / note"), [
    (" ", Some("whitespace")),
    (" / note", Some("comment")),
  ])
  assert_eq(tokens(s, "/ banner /  "), [("/ banner /  ", Some("comment"))])
  assert_eq(tokens(s, "x"), [("x", Some("comment"))])
  assert_eq(tokens(s, "\\ "), [("\\ ", Some("comment"))])
  assert_eq(tokens(s, "select"), [("select", Some("keyword"))])
  assert_eq(tokens(s, "\\"), [("\\", Some("comment"))])
  assert_eq(tokens(s, "x"), [("x", Some("comment"))])
  assert_eq(@q.tokenize("𠮷\r\n")[0][0].end, 2)
}

///|
test "dense q numeric line and bounded temporal fractions" {
  let s = @q.State::new()
  let dense = Array::make(10000, "1").join(" ")
  let spans = s.tokenize_line(dense)
  assert_eq(spans.length(), 19999)
  assert_eq(spans[19998].style, Some("number"))
  assert_eq(tokens(s, "12:34:56.1234567890 1234.12.31T 2e+3f"), [
    ("12:34:56.1234567890", Some("error")),
    (" ", Some("whitespace")),
    ("1234.12.31T", Some("temporal")),
    (" ", Some("whitespace")),
    ("2e+3f", Some("number")),
  ])
}
