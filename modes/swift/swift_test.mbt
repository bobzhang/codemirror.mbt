///|
fn tokens(state : @swift.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "vocabulary, definition handoff, properties and backtick identifiers" {
  let s = @swift.State::new()
  assert_eq(tokens(s, "let /* note */ name")[4], ("name", Some("def")))
  assert_eq(tokens(s, "self.$0 .`private`")[1], (".$0", Some("property")))
  assert_eq(tokens(s, "@Main #if Int nil")[0], ("@Main", Some("attribute")))
  assert_eq(tokens(s, "@Main #if Int nil")[2], ("#if", Some("builtin")))
  assert_eq(tokens(s, "@Main #if Int nil")[4], ("Int", Some("variable-2")))
  assert_eq(tokens(s, "`unclosed")[0], ("`", None))
}

///|
test "numeric alternatives retain an incomplete exponent or fraction" {
  let s = @swift.State::new()
  for
    (input, first) in [
      ("-0b1_0", "-0b1_0"),
      ("0o7_1", "0o7_1"),
      ("0x1.Fp-2", "0x1.Fp-2"),
      ("0xF.B", "0xF"),
      ("3e+2", "3"),
      ("-00_1.2e-1", "-00_1.2e-1"),
    ] {
    assert_eq(tokens(s, input)[0], (first, Some("number")))
  }
  assert_eq(tokens(s, ";..")[0], (";..", Some("punctuation")))
}

///|
test "multiline interpolation and nested block comments carry state" {
  let s = @swift.State::new()
  assert_eq(
    tokens(s, "\"\"\"😀 \\(f(1))")[0],
    ("\"\"\"😀 \\(", Some("string")),
  )
  assert_eq(tokens(s, "rest\"\"\"")[0], ("rest\"\"\"", Some("string")))
  assert_eq(tokens(s, "/* a /* b */ c")[0], ("/* a /* b */", Some("comment")))
  assert_eq(tokens(s, "𠮷*/let")[0], ("𠮷*/", Some("comment")))
  assert_eq(@swift.tokenize("func f()\r\n\r").length(), 3)
}
