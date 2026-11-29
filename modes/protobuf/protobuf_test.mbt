///|
fn spans(line : String) -> Array[(Int32, Int32, String?)] {
  @protobuf.tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "keywords have ASCII word boundaries and names retain UTF-16 offsets" {
  assert_eq(spans("MeSsAgE名 😀x int32_ int32"), [
    (0, 7, Some("keyword")),
    (7, 8, Some("variable")),
    (8, 9, None),
    (9, 12, Some("variable")),
    (12, 13, None),
    (13, 19, Some("variable")),
    (19, 20, None),
    (20, 25, Some("keyword")),
  ])
  assert_eq(spans("x名_2\u{a0}rpc"), [
    (0, 4, Some("variable")),
    (4, 5, None),
    (5, 8, Some("keyword")),
  ])
}

///|
test "signed literals, unfinished exponents and unstyled punctuation" {
  assert_eq(spans("=+0x2F,-.5D-2;12E+"), [
    (0, 1, None),
    (1, 6, Some("number")),
    (6, 7, None),
    (7, 13, Some("number")),
    (13, 14, None),
    (14, 16, Some("number")),
    (16, 17, Some("variable")),
    (17, 18, None),
  ])
}

///|
test "only closed strings match, doubled quotes and comment delimiters inside are literal" {
  assert_eq(spans("\"a\"\"//😀\"/'b''c'//𠮷"), [
    (0, 9, Some("string")),
    (9, 10, None),
    (10, 16, Some("string")),
    (16, 20, Some("comment")),
  ])
  assert_eq(spans("'abc"), [(0, 1, None), (1, 4, Some("variable"))])
}

///|
test "comments end at CRLF, CR and LF and empty lines are preserved" {
  assert_eq(@protobuf.tokenize("//😀\r\nRPC\r\n\n/\r"), [
    [{ start: 0, end: 4, style: Some("comment"), }],
    [{ start: 0, end: 3, style: Some("keyword"), }],
    [],
    [{ start: 0, end: 1, style: None, }],
    [],
  ])
}
