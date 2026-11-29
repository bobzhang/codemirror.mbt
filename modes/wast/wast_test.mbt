///|
fn tokens(s : @wast.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "WAST ordered prefixes, atoms, variables and numeric alternatives" {
  let s = @wast.State::new()
  assert_eq(tokens(s, "i32.add $abc:1 0x2p/3 nan:0x00 inf"), [
    ("i32.add", Some("keyword")),
    (" ", None),
    ("$abc:1", Some("variable-2")),
    (" ", None),
    ("0x2p/3", Some("number")),
    (" ", None),
    ("nan:0x00", Some("number")),
    (" ", None),
    ("inf", Some("number")),
  ])
  assert_eq(tokens(s, "funcref funcé"), [
    ("funcref", Some("atom")),
    (" ", None),
    ("func", Some("keyword")),
    ("é", None),
  ])
  assert_eq(tokens(s, "v128Xload"), [("v128Xload", Some("keyword"))])
  let raw = s.tokenize_line("v128😀load")
  assert_eq(raw[0].style, None)
  assert_eq(raw[2].start, 4)
  assert_eq(raw[2].end, 6)
}

///|
test "nested parentheses and multiline block comments share incremental state" {
  let s = @wast.State::new(indent_unit=3)
  ignore(s.tokenize_line("\t(module", tab_size=4))
  assert_eq(s.indent(""), Some(7))
  ignore(s.tokenize_line("  (func"))
  assert_eq(s.indent(")"), Some(7))
  assert_eq(tokens(s, "(; begin"), [
    ("(;", Some("comment")),
    (" begin", Some("comment")),
  ])
  assert_eq(s.indent(")"), None)
  assert_eq(tokens(s, "x\u2028y;)"), [
    ("x", Some("comment")),
    ("\u2028", Some("comment")),
    ("y;)", Some("comment")),
  ])
  assert_eq(tokens(s, "))"), [(")", None), (")", None)])
  assert_eq(s.indent(""), Some(0))
  assert_eq(@wast.tokenize("(\r\n\r)\n").map(l => l.length()), [1, 0, 1, 0])
}

///|
test "valid quoted WAST bytes and line terminators keep exact span offsets" {
  let s = @wast.State::new()
  assert_eq(tokens(s, "\"a\\20😀\""), [("\"a\\20😀\"", Some("string"))])
  assert_eq(tokens(s, ";;😀"), [(";;😀", Some("comment"))])
  assert_eq(tokens(s, ";;x\u2029"), [
    (";", None),
    (";", None),
    ("x", None),
    ("\u2029", None),
  ])
}

///|
test "repeated line-comment prefixes validate the terminator on each input" {
  let s = @wast.State::new()
  let prefix = ";".repeat(16000)
  assert_eq(s.tokenize_line(prefix + "\u2028").length(), 16001)
  assert_eq(tokens(s, prefix + "x"), [(prefix + "x", Some("comment"))])
  assert_eq(tokens(s, ";;\u2029;;x"), [
    (";", None),
    (";", None),
    ("\u2029", None),
    (";;x", Some("comment")),
  ])
}
