///|
fn tokens(s : @sas.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "SAS DATA, PROC and macro statements keep their own keyword and variable contexts" {
  let s = @sas.State::new()
  assert_eq(tokens(s, "data demo;"), [
    ("data", Some("builtin")),
    (" ", None),
    ("demo;", Some("variable-2")),
  ])
  assert_eq(tokens(s, "if x then do;"), [
    ("if", Some("def")),
    (" ", None),
    ("x ", None),
    ("then", Some("def")),
    (" ", None),
    ("do;", Some("def")),
  ])
  assert_eq(tokens(s, "foo.bar;"), [
    ("foo.", Some("variable-2")),
    ("bar;", None),
  ])
  assert_eq(tokens(s, "run;"), [("run;", Some("builtin"))])
  assert_eq(tokens(s, "proc print;"), [
    ("proc", Some("builtin")),
    (" ", None),
    ("print;", Some("variable-2")),
  ])
  assert_eq(tokens(s, "quit;"), [("quit;", Some("builtin"))])
  assert_eq(tokens(s, "%macro M;"), [
    ("%macro", Some("builtin")),
    (" ", None),
    ("M;", Some("variable-2")),
  ])
  assert_eq(tokens(s, "%let x=&y;"), [
    ("%let", Some("def")),
    (" ", None),
    ("x", Some("atom")),
    ("=", Some("operator")),
    ("&y;", Some("variable")),
  ])
  assert_eq(tokens(s, "%mend ;"), [
    ("%mend", Some("builtin")),
    (" ", None),
    (";", None),
  ])
}

///|
test "SAS comment and string callbacks carry across lines and tabbed indents" {
  let s = @sas.State::new()
  assert_eq(tokens(s, "\"a"), [("\"", Some("string")), ("a", Some("string"))])
  assert_eq(tokens(s, "/*"), [("/*", Some("comment"))])
  assert_eq(tokens(s, "x */"), [("x */", Some("comment"))])
  assert_eq(tokens(s, "finish\";"), [("finish\"", Some("string")), (";", None)])
  assert_eq(tokens(s, "\t * comment"), [
    ("\t ", None),
    ("* comment", Some("comment")),
  ])
  assert_eq(tokens(s, "a*b"), [
    ("a", None),
    ("*", Some("operator")),
    ("b", None),
  ])
}

///|
test "SAS number prefixes, textual operators and UTF-16 projection" {
  let s = @sas.State::new()
  assert_eq(tokens(s, "0x12 0017 07 .25e-3"), [
    ("0x12", Some("number")),
    (" ", None),
    ("0017", Some("number")),
    (" ", None),
    ("0", Some("number")),
    ("7", Some("number")),
    (" ", None),
    (".25e-3", Some("number")),
  ])
  assert_eq(tokens(s, "eq  GE"), [
    ("eq", Some("operator")),
    ("  ", None),
    ("GE", None),
  ])
  assert_eq(tokens(s, "𠮷foo"), [("𠮷", None), ("foo", None)])
  assert_eq(@sas.tokenize("𠮷\r\n").length(), 2)
}

///|
test "tab-separated SAS names keep the cursor on the dot when there is no literal space" {
  let s = @sas.State::new()
  let block = "data\twork.x;\trun\t;\t"
  let once = s.tokenize_line(block)
  let repeated = s.tokenize_line(block.repeat(2000))
  assert_eq(repeated.length(), once.length() * 2000)
  assert_eq(repeated[2].end, 9)
  assert_eq(repeated[2].style, Some("variable-2"))
  let emoji = @sas.State::new().tokenize_line("😀&")
  assert_eq(emoji.map(t => (t.start, t.end, t.style)), [
    (0, 2, None),
    (2, 3, Some("variable")),
  ])
}
