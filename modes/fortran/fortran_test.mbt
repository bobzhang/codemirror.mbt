///|
fn spans(
  state : @fortran.State,
  line : String,
) -> Array[(Int32, Int32, String?)] {
  state.tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "Fortran dotted operators and upstream number boundaries" {
  let state = @fortran.State::new()
  for
    op in [
      ".AND.", ".or.", ".Eq.", ".LT.", ".le.", ".gT.", ".GE.", ".ne.", ".not.", ".eqv.",
      ".nEqV.",
    ] {
    assert_eq(spans(state, op), [(0, op.length(), Some("operator"))])
  }
  assert_eq(spans(state, ".foo. .or"), [
    (0, 4, Some("variable")),
    (4, 5, Some("variable")),
    (5, 6, None),
    (6, 9, Some("variable")),
  ])
  assert_eq(spans(state, "1.E+2"), [
    (0, 3, Some("number")),
    (3, 4, Some("operator")),
    (4, 5, Some("number")),
  ])
}

///|
test "Fortran builtins, keywords, continued strings, and Unicode positions" {
  let state = @fortran.State::new()
  assert_eq(spans(state, "INTEGER :: Kind"), [
    (0, 7, Some("builtin")),
    (7, 8, None),
    (8, 10, Some("operator")),
    (10, 11, None),
    (11, 15, Some("builtin")),
  ])
  assert_eq(spans(state, "\"x\\"), [(0, 3, Some("string"))])
  assert_eq(spans(state, ""), [])
  assert_eq(spans(state, "  𠮷\"END"), [
    (0, 2, None),
    (2, 5, Some("string")),
    (5, 8, Some("keyword")),
  ])
  assert_eq(@fortran.tokenize("😀kind\r\n\u{a0}!😀\r"), [
    [{ start: 0, end: 6, style: Some("variable"), }],
    [
      { start: 0, end: 1, style: None, },
      { start: 1, end: 4, style: Some("comment"), },
    ],
    [],
  ])
}
