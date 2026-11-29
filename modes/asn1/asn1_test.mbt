///|
fn tokens(st : @asn1.State, line : String) -> Array[(String, String?)] {
  st.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "TTCN word classes are case-sensitive and keep hyphenated names together" {
  let s = @asn1.State::new()
  for
    (word, style) in [
      ("BEGIN", "keyword"),
      ("GET", "variable cmipVerbs"),
      ("NULL", "atom compareTypes"),
      ("current", "comment status"),
      ("APPLICATION", "variable-3 tags"),
      ("INTEGER", "builtin storage"),
      ("SUBSTRINGS", "string-2 modifier"),
      ("read-only", "atom accessTypes"),
      ("begin", "variable"),
    ] {
    assert_eq(tokens(s, word), [(word, Some(style))])
  }
  assert_eq(tokens(s, "x--y --data"), [
    ("x--y", Some("variable")),
    (" ", None),
    ("--data", Some("comment")),
  ])
  assert_eq(tokens(s, "10.2_a:||^^"), [
    ("10.2_a", Some("number")),
    (":", Some("punctuation")),
    ("||^^", Some("operator")),
  ])
}

///|
test "quote suffixes, escapes and multiline whitespace" {
  let s = @asn1.State::new()
  for literal in ["'101'B", "'12'h", "\"01\"O"] {
    assert_eq(tokens(s, literal), [(literal, Some("string"))])
  }
  assert_eq(tokens(s, "\"𠮷"), [("\"𠮷", Some("string"))])
  assert_eq(tokens(s, "   end\"H"), [("   ", None), ("end\"H", Some("string"))])
  let single = @asn1.State::new(multi_line_strings=false)
  ignore(tokens(single, "'open"))
  assert_eq(tokens(single, "BEGIN"), [("BEGIN", Some("keyword"))])
  ignore(tokens(single, "'ends in \\"))
  assert_eq(tokens(single, "x'"), [("x'", Some("string"))])
}

///|
test "custom word styles and scalar-aligned line ranges" {
  let words = { "😀abc": "custom" }
  let s = @asn1.State::new(word_styles=words)
  words["😀abc"] = "changed"
  assert_eq(tokens(s, "😀abc BEGIN"), [
    ("😀abc", Some("custom")),
    (" ", None),
    ("BEGIN", Some("variable")),
  ])
  let l = @asn1.tokenize("BEGIN\r\n\r𠮷abc\n")
  assert_eq(l[1], [])
  assert_eq(l[2], [{ start: 0, end: 5, style: Some("variable"), }])
  assert_eq(l[3], [])
}
