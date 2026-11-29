///|
fn tokens(s : @octave.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Octave distinguishes transpose, strings, signed complex numbers and reserved words" {
  let s = @octave.State::new()
  assert_eq(tokens(s, "if𠮷' sin(0xFj +.5D-2i)'"), [
    ("if", Some("keyword")),
    ("𠮷", Some("variable")),
    ("'", Some("operator")),
    (" ", None),
    ("sin", Some("builtin")),
    ("(", None),
    ("0xFj", Some("number")),
    (" ", None),
    ("+.5D-2i", Some("number")),
    (")", None),
    ("'", Some("operator")),
  ])
  assert_eq(tokens(s, "'a''b' \"unfinished"), [
    ("'a''b'", Some("string")),
    (" ", None),
    ("\"unfinished", Some("string error")),
  ])
  assert_eq(tokens(s, "1.e2 ~= == ./"), [
    ("1", Some("number")),
    (".", None),
    ("e2", Some("variable")),
    (" ", None),
    ("~", Some("operator")),
    ("=", None),
    (" ", None),
    ("==", Some("operator")),
    (" ", None),
    ("./", Some("operator")),
  ])
}

///|
test "a block comment stops at the last marker before a JS line terminator" {
  let s = @octave.State::new()
  assert_eq(tokens(s, "%{abc"), [("%{abc", Some("comment"))])
  assert_eq(tokens(s, "a\u2028%}"), [("a\u2028%}", Some("comment"))])
  assert_eq(tokens(s, "a %} 😀 %} 2"), [
    ("a %} 😀 %}", Some("comment")),
    (" ", None),
    ("2", Some("number")),
  ])
  assert_eq(@octave.tokenize("Inf\r\n").length(), 2)
}
