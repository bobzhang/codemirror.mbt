///|
fn tokens(state : @smalltalk.State, line : String) -> Array[(String, String?)] {
  state
  .tokenize_line(line)
  .map(span => (line[span.start:span.end].to_owned(), span.style))
}

///|
test "receiver expectations after operators, cascades, comments and brackets" {
  let state = @smalltalk.State::new()
  assert_eq(tokens(state, "myself size; yourself. Nil 16rFF"), [
    ("myself", Some("keyword")),
    (" ", None),
    ("size", None),
    (";", Some("operator")),
    (" ", None),
    ("yourself", None),
    (".", Some("operator")),
    (" ", None),
    ("Nil", Some("variable")),
    (" ", None),
    ("16rFF", Some("number")),
  ])
  assert_eq(tokens(state, "('lit' \"note\" superSize)"), [
    ("(", Some("bracket")),
    ("'lit'", Some("string")),
    (" ", None),
    ("\"note\"", Some("comment")),
    (" ", None),
    ("superSize", Some("keyword")),
    (")", Some("bracket")),
  ])
}

///|
test "quoted symbols, strings, comments and temporaries persist across lines" {
  let state = @smalltalk.State::new()
  assert_eq(tokens(state, "[| x 😀"), [
    ("[", Some("bracket")),
    ("|", None),
    (" ", None),
    ("x 😀", Some("variable")),
  ])
  assert_eq(tokens(state, "  y | self"), [
    ("  ", None),
    ("y ", Some("variable")),
    ("|", None),
    (" ", None),
    ("self", Some("keyword")),
  ])
  assert_eq(tokens(state, "#'one"), [("#'one", Some("string-2"))])
  assert_eq(tokens(state, "  two' 'open"), [
    ("  ", None),
    ("two'", Some("string-2")),
    (" ", None),
    ("'open", Some("string")),
  ])
  assert_eq(tokens(state, "close' \"open"), [
    ("close'", Some("string")),
    (" ", None),
    ("\"open", Some("comment")),
  ])
  assert_eq(tokens(state, "\"nil"), [
    ("\"", Some("comment")),
    ("nil", Some("keyword")),
  ])
  assert_eq(
    @smalltalk.tokenize("'one\r\n\ntwo'\r").map(line => line.length()),
    [1, 0, 1, 0],
  )
}

///|
test "scalar boundaries for bare characters and character and symbol literals" {
  let state = @smalltalk.State::new()
  assert_eq(
    state.tokenize_line("😀$𠮷#😀.").map(t => (t.start, t.end, t.style)),
    [
      (0, 2, None),
      (2, 5, Some("string-2")),
      (5, 8, Some("string-2")),
      (8, 9, Some("operator")),
    ],
  )
  assert_eq(tokens(state, "$<LF> $<x tail> #("), [
    ("$<LF>", Some("string-2")),
    (" ", None),
    ("$<x ", Some("string-2")),
    ("tail", None),
    (">", Some("operator")),
    (" ", None),
    ("#", Some("meta")),
    ("(", Some("bracket")),
  ])
}
