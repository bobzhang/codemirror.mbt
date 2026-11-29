///|
fn spans(line : String) -> Array[(Int32, Int32, String?)] {
  @idl.tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "IDL identifies complete names and word operators" {
  assert_eq(spans("PRO 😀x, ABS(x)"), [
    (0, 3, Some("keyword")),
    (3, 4, None),
    (4, 7, Some("variable")),
    (7, 8, None),
    (8, 9, None),
    (9, 12, Some("builtin")),
    (12, 13, None),
    (13, 14, Some("variable")),
    (14, 15, None),
  ])
  for
    op in ["AND", "OR", "XOR", "NOT", "MOD", "EQ", "NE", "LT", "LE", "GT", "GE"] {
    assert_eq(spans(op), [(0, op.length(), Some("operator"))])
  }
  assert_eq(spans("ENDé OR query_ query_image"), [
    (0, 4, Some("variable")),
    (4, 5, None),
    (5, 7, Some("operator")),
    (7, 8, None),
    (8, 14, Some("variable")),
    (14, 15, None),
    (15, 26, Some("builtin")),
  ])
}

///|
test "IDL whitespace separates complete identifiers" {
  for
    separator in [
      "\u{a0}", "\u{1680}", "\u{2003}", "\u{2028}", "\u{3000}", "\u{feff}",
    ] {
    assert_eq(spans("IF" + separator + "THEN"), [
      (0, 2, Some("keyword")),
      (2, 3, None),
      (3, 7, Some("keyword")),
    ])
  }
}

///|
test "IDL matches numeric prefixes and preserves incomplete exponents" {
  assert_eq(spans("-0x2F .25D-2 1E+ +"), [
    (0, 5, Some("number")),
    (5, 6, None),
    (6, 12, Some("number")),
    (12, 13, None),
    (13, 14, Some("number")),
    (14, 15, Some("variable")),
    (15, 16, Some("operator")),
    (16, 17, None),
    (17, 18, Some("operator")),
  ])
}

///|
test "IDL strings take doubled quotes and comments take the rest of the line" {
  assert_eq(spans("\"a\"\"b\";😀"), [
    (0, 6, Some("string")),
    (6, 9, Some("comment")),
  ])
  assert_eq(spans("'a''x"), [
    (0, 3, Some("string")),
    (3, 4, None),
    (4, 5, Some("variable")),
  ])
  assert_eq(@idl.tokenize("if\r\n;𠮷\r"), [
    [{ start: 0, end: 2, style: Some("keyword"), }],
    [{ start: 0, end: 3, style: Some("comment"), }],
    [],
  ])
}
