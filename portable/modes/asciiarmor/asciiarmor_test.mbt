///|
fn spans(
  s : @asciiarmor.State,
  line : String,
) -> Array[(Int32, Int32, String?)] {
  s.tokenize_line(line).map(t => (t.start, t.end, t.style))
}

///|
test "headers, blank lines, base64 and matching footer" {
  let s = @asciiarmor.State::new()
  assert_eq(spans(s, "-----BEGIN PGP 😀-----\t"), [(0, 23, Some("tag"))])
  assert_eq(spans(s, "V_1: test"), [
    (0, 4, Some("atom")),
    (4, 9, Some("string")),
  ])
  assert_eq(spans(s, "  "), [(0, 2, None)])
  assert_eq(spans(s, ""), [])
  assert_eq(spans(s, "ab+/=😀_"), [
    (0, 5, None),
    (5, 7, Some("error")),
    (7, 8, Some("error")),
  ])
  assert_eq(spans(s, "-----END BAD-----"), [(0, 17, Some("error"))])
  assert_eq(spans(s, "-----END PGP 😀-----"), [(0, 20, Some("tag"))])
  assert_eq(spans(s, "junk"), [(0, 4, Some("error"))])
}

///|
test "header value can start on the next line and missing separator marks the first body line" {
  let s = @asciiarmor.State::new()
  ignore(s.tokenize_line("-----BEGIN -----"))
  assert_eq(spans(s, "Key:"), [(0, 4, Some("atom"))])
  ignore(s.tokenize_line(""))
  assert_eq(spans(s, "value"), [(0, 5, Some("string"))])
  assert_eq(spans(s, "YQ=="), [(0, 4, Some("error"))])
  assert_eq(spans(s, "YQ=="), [(0, 4, None)])
  assert_eq(spans(s, "-----END -----"), [(0, 14, Some("tag"))])
}

///|
test "line separators are allowed after the delimiter and excluded from its label" {
  let s = @asciiarmor.State::new()
  assert_eq(spans(s, "-----BEGIN x\u{2028}y-----"), [(0, 19, Some("error"))])
  assert_eq(spans(s, "-----BEGIN x------\u{2028}"), [(0, 19, Some("tag"))])
  ignore(s.tokenize_line(""))
  assert_eq(spans(s, "-----END x------"), [(0, 16, Some("tag"))])
}
