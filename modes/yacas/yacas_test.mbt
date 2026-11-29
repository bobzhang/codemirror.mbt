///|
fn tokens(state : @yacas.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "rule priority, patterns, functions and number forms" {
  let state = @yacas.State::new()
  assert_eq(tokens(state, "10 # F  (x_IsList, _x)"), [
    ("10 #", Some("qualifier")),
    (" ", None),
    ("F  ", Some("variable")),
    ("(", Some("bracket")),
    ("x_IsList", Some("variable-3")),
    (",", Some("operator")),
    (" ", None),
    ("_x", Some("variable-3")),
    (")", Some("bracket")),
  ])
  assert_eq(tokens(state, ".5E-2+2.e3+4e+"), [
    (".5E-2", Some("number")),
    ("+", Some("operator")),
    ("2.e3", Some("number")),
    ("+", Some("operator")),
    ("4", Some("number")),
    ("e", Some("variable-2")),
    ("+", Some("operator")),
  ])
  assert_eq(tokens(state, "_ association'Key $foo"), [
    ("_", Some("operator")),
    (" ", None),
    ("association'Key", Some("variable-2")),
    (" ", None),
    ("$foo", Some("variable-2")),
  ])
}

///|
test "multiline literals and comments keep separate state" {
  let state = @yacas.State::new()
  assert_eq(tokens(state, "\"a\\\"b"), [("\"a\\\"b", Some("string"))])
  assert_eq(tokens(state, "  😀\"/*open*"), [
    ("  ", None),
    ("😀\"", Some("string")),
    ("/*open*", Some("comment")),
  ])
  assert_eq(tokens(state, "/"), [("/", Some("comment"))])
  assert_eq(tokens(state, "*/x//𐐀"), [
    ("*/", Some("comment")),
    ("x", Some("variable-2")),
    ("//𐐀", Some("comment")),
  ])
  assert_eq(@yacas.tokenize("/*x\r\n\r*/\r").map(line => line.length()), [
    1, 0, 1, 0,
  ])
}

///|
test "invalid input advances one scalar and the next token is still recognized" {
  let spans = @yacas.State::new().tokenize_line("😀名+1")
  assert_eq(spans.map(t => (t.start, t.end, t.style)), [
    (0, 2, Some("error")),
    (2, 3, Some("error")),
    (3, 4, Some("operator")),
    (4, 5, Some("number")),
  ])
}
