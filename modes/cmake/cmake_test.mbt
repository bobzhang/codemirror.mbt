///|
fn spans(state : @cmake.State, line : String) -> Array[(Int32, Int32, String?)] {
  state.tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "CMake recognizes commands, variables, brackets and comments" {
  let state = @cmake.State::new()
  assert_eq(spans(state, "set (VAR ${HOME})"), [
    (0, 4, Some("def")),
    (4, 5, Some("bracket")),
    (5, 8, None),
    (8, 9, None),
    (9, 16, Some("variable-2")),
    (16, 17, Some("bracket")),
  ])
  assert_eq(spans(state, "#name(a)"), [(0, 8, Some("comment"))])
  assert_eq(spans(state, "$x} $${z} ${-"), [
    (0, 3, Some("variable-2")),
    (3, 4, None),
    (4, 5, Some("variable")),
    (5, 9, Some("variable-2")),
    (9, 10, None),
    (10, 11, Some("variable")),
    (11, 12, None),
    (12, 13, None),
  ])
}

///|
test "CMake variables interrupt double-quoted and continued strings" {
  let state = @cmake.State::new()
  assert_eq(spans(state, "\"x${A}\\$B"), [
    (0, 2, Some("string")),
    (2, 6, Some("variable-2")),
    (6, 9, Some("string")),
  ])
  assert_eq(spans(state, ""), [])
  assert_eq(spans(state, " 😀\""), [(0, 1, None), (1, 4, Some("string"))])
  assert_eq(spans(state, "'a $NO'"), [(0, 7, Some("string"))])
}

///|
test "CMake recognizes a command after consuming a complete supplementary scalar" {
  assert_eq(@cmake.tokenize("😀foo(𠮷)\r\n#comment\r"), [
    [
      { start: 0, end: 2, style: None, },
      { start: 2, end: 5, style: Some("def"), },
      { start: 5, end: 6, style: Some("bracket"), },
      { start: 6, end: 8, style: None, },
      { start: 8, end: 9, style: Some("bracket"), },
    ],
    [{ start: 0, end: 8, style: Some("comment"), }],
    [],
  ])
}

///|
test "CMake highlights a long decimal as one number" {
  let number = "7".repeat(8000)
  assert_eq(spans(@cmake.State::new(), number), [(0, 8000, Some("number"))])
}

///|
test "CMake recognizes single-letter commands after numbers of any length" {
  for digits in ["1", "12"] {
    let line = "set(v " + digits + " x(y))"
    let words = @cmake.tokenize(line)[0].filter(s => s.style == Some("def"))
    assert_eq(
      words.map(s => line.clamped_view(start=s.start, end=s.end).to_owned()),
      ["set", "x"],
    )
  }
}
