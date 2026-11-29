///|
fn spans(s : @http.State, line : String) -> Array[(Int32, Int32, String?)] {
  s.tokenize_line(line).map(t => (t.start, t.end, t.style))
}

///|
test "request path, headers, continuations and opaque body" {
  let s = @http.State::new()
  assert_eq(spans(s, "GET\t/😀 HTTP/1.1"), [
    (0, 3, Some("keyword")),
    (3, 4, None),
    (4, 7, Some("string-2")),
    (7, 8, None),
    (8, 16, Some("keyword")),
  ])
  assert_eq(spans(s, "X: 𠮷"), [(0, 2, Some("atom")), (2, 5, Some("string"))])
  assert_eq(spans(s, "\tx"), [(0, 2, Some("string"))])
  assert_eq(spans(s, "bad\u{2028}:v"), [(0, 6, Some("error"))])
  assert_eq(spans(s, ""), [])
  assert_eq(spans(s, "X: 😀"), [(0, 5, None)])
}

///|
test "response status classes accept leading zeroes and reject large numbers" {
  for
    (code, style) in [
      ("000100", "positive informational"),
      ("200", "positive success"),
      ("399", "positive redirect"),
      ("400", "negative client-error"),
      ("599", "negative server-error"),
      ("0000", "error"),
      ("600", "error"),
      ("999999999999999999999999", "error"),
    ] {
    let s = @http.State::new()
    assert_eq(
      s.tokenize_line("HTTP/1.1 " + code + " text")[2].style,
      Some(style),
    )
    assert_eq(spans(s, ":"), [(0, 1, Some("atom"))])
  }
}

///|
test "invalid start lines and incomplete protocols switch to headers" {
  let s = @http.State::new()
  assert_eq(spans(s, "BAD\u{a0}/"), [(0, 5, Some("error"))])
  assert_eq(spans(s, "key:v"), [(0, 4, Some("atom")), (4, 5, Some("string"))])
  let s = @http.State::new()
  assert_eq(s.tokenize_line("GET / HTTP/1.1 ")[4].style, Some("error"))
  assert_eq(@http.tokenize("x\r\n\rbody\n").length(), 4)
}
