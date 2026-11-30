///|
fn tokens(
  s : @cobol.State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[(String, String?)] {
  s
  .tokenize_line(line, tab_size~)
  .map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "fixed columns count tab stops while token offsets count UTF-16 units" {
  let s = @cobol.State::new()
  assert_eq(tokens(s, "😀1234*𠮷"), [
    ("😀", Some("def")),
    ("1", Some("def")),
    ("2", Some("def")),
    ("3", Some("def")),
    ("4", Some("def")),
    ("*𠮷", Some("comment")),
  ])
  assert_eq(tokens(s, "\tMOVE"), [("\t", None), ("MOVE", Some("keyword"))])
  assert_eq(tokens(s, "\t*ok", tab_size=6), [
    ("\t", None),
    ("*ok", Some("comment")),
  ])
  let line = " ".repeat(70) + "ADDtail"
  assert_eq(tokens(s, line), [
    (" ".repeat(70), None),
    ("AD", None),
    ("Dtail", Some("header")),
  ])
}

///|
test "quotes resume across lines and COBOL numbers retain optional exponent digits" {
  let s = @cobol.State::new()
  assert_eq(tokens(s, "       \"abc"), [
    ("       ", None),
    ("\"", Some("string")),
    ("abc", Some("string")),
  ])
  assert_eq(tokens(s, "  x''y."), [
    ("  ", None),
    ("x''", Some("string")),
    ("y", Some("def")),
    (".", Some("link")),
  ])
  assert_eq(tokens(s, "       -3.2e+ 0xfA"), [
    ("       ", None),
    ("-3.2e+", Some("number")),
    (" ", None),
    ("0xfA", Some("number")),
  ])
}

///|
test "header on a trailing surrogate keeps its quote out of the next line" {
  let s = @cobol.State::new()
  let prefix = " ".repeat(71)
  let header = " ".repeat(7) + "'"
  assert_eq(tokens(s, prefix + "😀" + header), [
    (prefix, None),
    ("😀", None),
    (header, Some("header")),
  ])
  assert_eq(tokens(s, "000100 MOVE X")[7], ("MOVE", Some("keyword")))
}

///|
test "wide tab stops stay beyond the last fixed-format column" {
  assert_eq(tokens(@cobol.State::new(), "\t\tMOVE", tab_size=1_073_741_824), [
    ("\t\t", None),
    ("M", None),
    ("O", None),
    ("V", None),
    ("E", None),
  ])
}
