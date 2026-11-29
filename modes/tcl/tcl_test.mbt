///|
fn tokens(state : @tcl.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "word boundaries and case folding use the same UTF-16 offsets on every backend" {
  let line = "breaK 😀set sİt TcL"
  assert_eq(
    @tcl.State::new().tokenize_line(line).map(t => (t.start, t.end, t.style)),
    [
      (0, 5, Some("keyword")),
      (5, 6, None),
      (6, 11, None),
      (11, 12, None),
      (12, 15, None),
      (15, 16, None),
      (16, 19, None),
    ],
  )
  assert_eq(tokens(@tcl.State::new(), "1e.0 2_34 != ${a:b}.x"), [
    ("1e.0", Some("number")),
    (" ", None),
    ("2_34", Some("number")),
    (" ", None),
    ("!=", Some("comment")),
    (" ", None),
    ("${a:b}", Some("builtin")),
    (".", None),
    ("x", None),
  ])
}

///|
test "variable and secondary keywords enable parameter strings across lines" {
  let state = @tcl.State::new()
  assert_eq(tokens(state, "if('x')"), [
    ("if", Some("keyword")),
    ("(", None),
    ("'x", None),
    ("'", None),
    (")", None),
  ])
  assert_eq(tokens(state, "Or ('a"), [
    ("Or", Some("keyword")),
    (" ", None),
    ("(", None),
    ("'a", Some("string")),
  ])
  assert_eq(tokens(state, "  b' )"), [
    ("  ", None),
    ("b'", Some("string")),
    (" ", None),
    (")", None),
  ])
  assert_eq(tokens(state, "\"x y/\"/"), [
    ("\"x y", Some("comment")),
    ("/", Some("comment")),
    ("\"", Some("comment")),
    ("/", Some("comment")),
  ])
  assert_eq(tokens(state, "$f('😀')"), [
    ("$f", Some("builtin")),
    ("(", None),
    ("'😀'", Some("string")),
    (")", None),
  ])
}

///|
test "block comment and unparsed delimiters restart their partial match on each line" {
  let s = @tcl.State::new()
  assert_eq(tokens(s, "#*open*"), [("#*open*", Some("comment"))])
  assert_eq(tokens(s, " #*# SET"), [
    (" ", None),
    ("#*#", Some("comment")),
    (" ", None),
    ("SET", Some("keyword")),
  ])
  assert_eq(tokens(s, "#  [ [ ]]]#"), [("#  [ [ ]]]#", Some("meta"))])
  assert_eq(tokens(s, "] # ] ] # set"), [
    ("] # ] ] #", Some("meta")),
    (" ", None),
    ("set", Some("keyword")),
  ])
  assert_eq(@tcl.tokenize("a\r\n\r#\n").map(l => l.length()), [1, 0, 1, 0])
}
