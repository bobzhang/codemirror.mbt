///|
fn spans(line : String) -> Array[(Int32, Int32, String?)] {
  @dtd.State::new().tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "declaration, tag suffixes, atoms and fallback keep scalar-aligned offsets" {
  assert_eq(spans("<!ELEMENT ab+|#PCDATA>"), [
    (0, 9, Some("keyword")),
    (9, 10, None),
    (10, 12, Some("tag")),
    (12, 13, None),
    (13, 14, Some("keyword")),
    (14, 21, Some("atom")),
    (21, 22, None),
  ])
  assert_eq(spans("😀ab+"), [(0, 4, Some("tag")), (4, 5, None)])
  assert_eq(spans("a?"), [(0, 1, Some("tag")), (1, 2, None)])
  assert_eq(spans("𠮷%"), [(0, 3, None)])
  assert_eq(spans("%1 *"), [
    (0, 2, Some("tag")),
    (2, 3, None),
    (3, 4, Some("number")),
  ])
}

///|
test "quoted declarations, SGML comments and processing instructions cross lines" {
  let parts = @dtd.tokenize("<?xml\r\n\r?>x\n<!---->\n  --> \"x\\\"\n😀\"")
  assert_eq(parts[0][0].style, Some("meta"))
  assert_eq(parts[1], [])
  assert_eq(parts[2][0], { start: 0, end: 2, style: Some("meta"), })
  assert_eq(parts[3][0].style, Some("comment"))
  assert_eq(parts[4][0].style, None)
  assert_eq(parts[4][1].style, Some("comment"))
  assert_eq(parts[4].last().unwrap().style, Some("string"))
  assert_eq(parts[5], [{ start: 0, end: 3, style: Some("string"), }])
}

///|
test "indentation uses declaration depth, last token kind and closing text" {
  let st = @dtd.State::new(indent_unit=3, base=4)
  assert_eq(st.indent("x"), 4)
  assert_eq(st.indent(">"), -2)
  ignore(st.tokenize_line("<!ELEMENT"))
  assert_eq(st.indent("x"), 7)
  assert_eq(st.indent(">"), 4)
  assert_eq(st.indent("item>"), 7)
  ignore(st.tokenize_line("[ ab"))
  assert_eq(st.indent("x"), 10)
  assert_eq(st.indent(">"), 7)
  ignore(st.tokenize_line("]"))
  assert_eq(st.indent("x"), 7)
  assert_eq(st.indent("<x>"), 4)
  ignore(st.tokenize_line(">"))
  assert_eq(st.indent("x"), 4)
  let other = @dtd.State::new(indent_unit=3, base=4)
  assert_eq(other.indent("<x>"), 1)
  assert_eq(st.indent("<x>"), 4)
}
