///|
fn tokens(state : @mbox.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "envelopes, folded fields, and blank lines between headers and the body" {
  let s = @mbox.State::new()
  assert_eq(tokens(s, "From  a@b c"), [
    ("From ", Some("atom")),
    (" ", Some("atom")),
    ("a@b", Some("link")),
    (" c", Some("atom")),
  ])
  assert_eq(tokens(s, "To: 😀<a>"), [
    ("To: ", Some("atom")),
    ("😀", Some("string")),
    ("<a>", Some("string link")),
  ])
  assert_eq(tokens(s, "\t<x>"), [("\t", None), ("<x>", Some("string link"))])
  assert_eq(tokens(s, "X-Test:value"), [
    ("X-Test:", Some("atom")),
    ("value", Some("string")),
  ])
  assert_eq(tokens(s, "Subject: <abc>"), [
    ("Subject: ", Some("atom")),
    ("<abc>", Some("header")),
  ])
  assert_eq(tokens(s, ""), [])
  assert_eq(tokens(s, "X-Test:value"), [("X-Test:value", None)])
  assert_eq(@mbox.tokenize("To: <𠮷>\r\n\r")[0][1].end, 8)
}

///|
test "email lookahead observes the different rules for dot and a negated space" {
  let s = @mbox.State::new()
  assert_eq(tokens(s, "From a\u{2028}@b"), [
    ("From ", Some("atom")),
    ("a\u{2028}@b", Some("link")),
  ])
  assert_eq(tokens(s, "From x\u{2028} a@b"), [
    ("From ", Some("atom")),
    ("x\u{2028} a@b", Some("atom")),
  ])
  assert_eq(tokens(s, "To: <a\u{2028}> b<c>"), [
    ("To: ", Some("atom")),
    ("<a\u{2028}> b<c>", Some("string")),
  ])
}

///|
test "the longest standard field is recognized outside an existing header block" {
  let s = @mbox.State::new()
  assert_eq(tokens(s, "Resent-Message-ID: <x>"), [
    ("Resent-Message-ID: ", Some("atom")),
    ("<x>", Some("string link")),
  ])
}
