///|
fn seq(s : @sparql.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "keywords and builtins use ASCII case folding and anchored names" {
  let s = @sparql.State::new()
  assert_eq(seq(s, "SeLeCt ENCODE_FOR_URI K whereX"), [
    ("SeLeCt", Some("keyword")),
    (" ", None),
    ("ENCODE_FOR_URI", Some("builtin")),
    (" ", None),
    ("K", Some("variable")),
    (" ", None),
    ("whereX", Some("variable")),
  ])
  assert_eq(seq(s, "? ?x$é·_ $😀").map(x => x.1), [
    Some("operator"),
    None,
    Some("variable-2"),
    Some("variable-2"),
    None,
    Some("variable-2"),
    Some("variable"),
  ])
  assert_eq(seq(s, "?\u{0300}")[0].0, "?")
  assert_eq(seq(s, "?x\u{0300}\u{203F}")[0].0, "?x\u{0300}\u{203F}")
}

///|
test "QName prefixes and local names honor escape, percent, colon and dot boundaries" {
  let s = @sparql.State::new()
  for input in ["x:", "x.:x", "ex.x-2:v", ":a\\?x%aB", ":p.\\#", ":A:B"] {
    if input == "x.:x" {
      assert_eq(seq(s, input)[0], ("x", Some("variable")))
    } else {
      assert_eq(seq(s, input), [(input, Some("atom"))])
    }
  }
  assert_eq(seq(s, ":x.")[0].0, ":x")
  assert_eq(seq(s, ":x.%G0")[0].0, ":x.")
  assert_eq(seq(s, "<a/b>")[0], ("<a/b>", Some("atom")))
  assert_eq(seq(s, "<=")[0], ("<", Some("operator")))
  assert_eq(seq(s, "@en-US_")[0], ("@en-US", Some("meta")))
}

///|
test "strings retain their delimiter across whitespace, comments and line breaks" {
  let s = @sparql.State::new()
  assert_eq(seq(s, "'𠮷\\'"), [("'𠮷\\'", Some("string"))])
  assert_eq(seq(s, "\t#still'."), [
    ("\t", None),
    ("#still'", Some("string")),
    (".", Some("bracket")),
  ])
  assert_eq(seq(s, "# 😀"), [("# 😀", Some("comment"))])
  assert_eq(@sparql.tokenize("\r\n\r😀\n").map(row => row.length()), [
    0, 0, 1, 0,
  ])
}

///|
test "long failed prefixes preserve dotted tokens and do not leak to the next line" {
  let st = @sparql.State::new()
  let count = 10000
  let spans = st.tokenize_line("x.".repeat(count))
  assert_eq(spans.length(), count * 2)
  assert_eq(spans[0].style, Some("variable"))
  assert_eq(spans[spans.length() - 1].style, Some("bracket"))
  assert_eq(seq(st, "x.x:x"), [("x.x:x", Some("atom"))])
}
