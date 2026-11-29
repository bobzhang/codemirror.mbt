///|
fn spans(s : @gas.State, line : String) -> Array[(Int32, Int32, String?)] {
  s.tokenize_line(line).map(t => (t.start, t.end, t.style))
}

///|
test "x86 directives, registers, labels and number prefixes" {
  let s = @gas.State::new()
  assert_eq(spans(s, ".WORD EAX,0xF #😀"), [
    (0, 5, Some("builtin")),
    (5, 6, None),
    (6, 9, Some("variable-2")),
    (9, 10, None),
    (10, 13, Some("number")),
    (13, 14, None),
    (14, 17, Some("comment")),
  ])
  assert_eq(spans(s, "eax: =name 0x"), [
    (0, 4, Some("tag")),
    (4, 5, None),
    (5, 10, Some("tag")),
    (10, 11, None),
    (11, 13, Some("number")),
  ])
}

///|
test "ARM and generic dialects select their own comment and register rules" {
  let x86 = @gas.State::new(architecture="")
  assert_eq(spans(x86, "EAX #1"), [
    (0, 3, Some("variable-2")),
    (3, 4, None),
    (4, 6, Some("comment")),
  ])
  let s = @gas.State::new(architecture="ArMv6")
  assert_eq(spans(s, "R0 #12 @hi"), [
    (0, 2, Some("variable")),
    (2, 3, None),
    (3, 6, Some("number")),
    (6, 7, None),
    (7, 10, Some("comment")),
  ])
  let s = @gas.State::new(architecture="unknown")
  assert_eq(spans(s, "eax#😀"), [(0, 3, None), (3, 4, None), (4, 6, None)])
}

///|
test "block comments persist; strings stop at unescaped quotes" {
  let s = @gas.State::new()
  assert_eq(spans(s, "/*😀"), [(0, 4, Some("comment"))])
  assert_eq(spans(s, ""), [])
  assert_eq(spans(s, "*/\"a\\\"😀\""), [
    (0, 2, Some("comment")),
    (2, 9, Some("string")),
  ])
  let lines = @gas.tokenize("/*\r\n*/\r")
  assert_eq(lines[1], [{ start: 0, end: 2, style: Some("comment"), }])
  assert_eq(lines[2], [])
}
