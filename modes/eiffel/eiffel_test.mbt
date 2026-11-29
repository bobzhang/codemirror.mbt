///|
fn tokens(state : @eiffel.State, line : String) -> Array[(String, String?)] {
  state
  .tokenize_line(line)
  .map(span => (line[span.start:span.end].to_owned(), span.style))
}

///|
test "case-sensitive keywords, tags, suffixes and combined operators" {
  let s = @eiffel.State::new()
  assert_eq(tokens(s, "class CLASS Void void Foo ABC_1 x? x!"), [
    ("class", Some("keyword")),
    (" ", None),
    ("CLASS", Some("tag")),
    (" ", None),
    ("Void", Some("keyword")),
    (" ", None),
    ("void", Some("variable")),
    (" ", None),
    ("Foo", Some("variable")),
    (" ", None),
    ("ABC_1", Some("tag")),
    (" ", None),
    ("x?", Some("variable")),
    (" ", None),
    ("x!", Some("variable")),
  ])
  assert_eq(tokens(s, "and then := +-/ --😀"), [
    ("and", Some("keyword")),
    (" ", None),
    ("then", Some("keyword")),
    (" ", None),
    (":=", Some("operator")),
    (" ", None),
    ("+-/", Some("operator")),
    (" ", None),
    ("--😀", Some("comment")),
  ])
}

///|
test "digit scanner and partially anchored decimal classification" {
  let s = @eiffel.State::new()
  assert_eq(tokens(s, "0b01 0C77 0xB 0xFE 1.2c?"), [
    ("0b01", Some("number")),
    (" ", None),
    ("0C77", Some("number")),
    (" ", None),
    ("0xB", Some("number")),
    (" ", None),
    ("0x", Some("variable")),
    ("FE", Some("tag")),
    (" ", None),
    ("1.2c?", Some("number")),
  ])
  assert_eq(tokens(s, "0b.2 0c8 23! .5"), [
    ("0b.2", Some("number")),
    (" ", None),
    ("0c8", Some("variable")),
    (" ", None),
    ("23!", Some("variable")),
    (" ", None),
    (".", None),
    ("5", Some("number")),
  ])
}

///|
test "percent escapes apply within each physical line of a continued literal" {
  let s = @eiffel.State::new()
  assert_eq(tokens(s, "\"a%\"b%%\" X"), [
    ("\"a%\"b%%\"", Some("string")),
    (" ", None),
    ("X", Some("tag")),
  ])
  assert_eq(tokens(s, "'open%"), [("'open%", Some("string"))])
  assert_eq(tokens(s, ""), [])
  assert_eq(tokens(s, "'😀名"), [
    ("'", Some("string")),
    ("😀", None),
    ("名", None),
  ])
  assert_eq(
    @eiffel.tokenize("\"😀\r\n𐐀\"\r").map(line => {
      line.map(t => (t.start, t.end, t.style))
    }),
    [[(0, 3, Some("string"))], [(0, 3, Some("string"))], []],
  )
}
