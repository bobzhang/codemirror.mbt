///|
fn seq(s : @webidl.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "definition names, hyphenated identifiers and typedef terminators" {
  let s = @webidl.State::new()
  assert_eq(seq(s, "interface-A"), [
    ("interface", Some("keyword")),
    ("-", None),
    ("A", Some("def")),
  ])
  assert_eq(seq(s, "typedef sequence<Foo> _A-X ;"), [
    ("typedef", Some("keyword")),
    (" ", None),
    ("sequence", Some("variable-3")),
    ("<", Some("operator")),
    ("Foo", Some("variable")),
    (">", Some("operator")),
    (" ", None),
    ("_A-X", Some("def")),
    (" ", None),
    (";", None),
  ])
  assert_eq(seq(s, "readonlyLong")[0].1, Some("variable"))
  assert_eq(seq(s, "Clamp true")[0].1, Some("builtin"))
  assert_eq(seq(s, "NaN")[0].1, Some("atom"))
}

///|
test "types are contextual around implements, inheritance and adjacent assignment words" {
  let s = @webidl.State::new()
  for source in ["long implements X", "long =test"] {
    assert_eq(seq(s, source)[0].1, Some("builtin"))
  }
  for source in ["long = test", "long ::=A", "long implementsSuffix"] {
    assert_eq(seq(s, source)[0].1, Some("variable-3"))
  }
  ignore(seq(s, ":"))
  assert_eq(seq(s, "long")[0].1, Some("builtin"))
}

///|
test "integer matching precedes floats and exponent suffixes" {
  let s = @webidl.State::new()
  assert_eq(seq(s, "-0Xfa 08 1.24e-4 .5E+2 1e6"), [
    ("-0Xfa", Some("number")),
    (" ", None),
    ("0", Some("number")),
    ("8", Some("number")),
    (" ", None),
    ("1", Some("number")),
    (".24e-4", Some("number")),
    (" ", None),
    (".5E+2", Some("number")),
    (" ", None),
    ("1", Some("number")),
    ("e6", Some("variable")),
  ])
}

///|
test "block comments stop at JavaScript line terminators and preserve UTF-16 spans" {
  let s = @webidl.State::new()
  assert_eq(seq(s, "/*x\u{2028}*/😀"), [
    ("/*x", Some("comment")),
    ("\u{2028}", None),
    ("*/", Some("comment")),
    ("😀", None),
  ])
  assert_eq(seq(s, "\"a𠮷\"")[0], ("\"a𠮷\"", Some("string")))
  assert_eq(seq(s, "\"open")[0], ("\"", None))
  assert_eq(@webidl.tokenize("\r\n\r😀\n").map(row => row.length()), [
    0, 0, 1, 0,
  ])
}
