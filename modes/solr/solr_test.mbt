///|
fn words(s : @solr.State, text : String) -> Array[(String, String?)] {
  s.tokenize_line(text).map(t => (text[t.start:t.end].to_owned(), t.style))
}

///|
test "Solr fields, Boolean operators and scalar-aligned terms" {
  let s = @solr.State::new()
  assert_eq(words(s, "😀AND:x|y&&NOT TO: -1^2"), [
    ("😀AND", Some("field")),
    (":", None),
    ("x", Some("string")),
    ("|", Some("operator")),
    ("y", Some("string")),
    ("&&", Some("operator")),
    ("NOT", Some("operator")),
    (" ", None),
    ("TO", Some("operator")),
    (":", None),
    (" ", None),
    ("-", Some("operator negative")),
    ("1", Some("number")),
    ("^", Some("operator boost")),
    ("2", Some("number")),
  ])
  let lines = @solr.tokenize("😀a\u2028x:\r\n")
  assert_eq(lines.length(), 2)
  assert_eq(lines[0].map(t => (t.start, t.end)), [
    (0, 3),
    (3, 4),
    (4, 5),
    (5, 6),
  ])
}

///|
test "Solr numbers use the canonical spelling of their binary64 value" {
  let s = @solr.State::new()
  for
    number in [
      "1", "0", "1.5", "NaN", "Infinity", "9007199254740992", "10009876543210000",
      "1000987654321000.1", "1000000000000.0001", "100000000000000.03", "100000000000000000000",
      "10000000000000178000", "12345678901234567000", "0.000001", "0.0000012345678901234567",
    ] {
    assert_eq(words(s, number), [(number, Some("number"))])
  }
  for
    text in [
      "00", "1.0", ".5", "0.0000001", "1e2", "0xff", "12345678901234.123456", "0.12345678901234567890",
      "10000000000000002853", "10000000000000178001", "nan", "9007199254740993",
      "10009876543210001", "9007199254740992.5", "123456789012345678901234567890",
    ] {
    assert_eq(words(s, text), [(text, Some("string"))])
  }
}

///|
test "continued quotes preserve escapes and skip leading whitespace" {
  let s = @solr.State::new()
  assert_eq(words(s, "\"a\\"), [("\"a\\", Some("string"))])
  assert_eq(words(s, ""), [])
  assert_eq(words(s, "  你\\\"😀\"+"), [
    ("  ", None),
    ("你\\\"😀\"", Some("string")),
    ("+", Some("operator positive")),
  ])
  assert_eq(words(s, "\"b\\\\"), [("\"b\\\\", Some("string"))])
  assert_eq(words(s, "oR"), [("oR", Some("operator"))])
}
