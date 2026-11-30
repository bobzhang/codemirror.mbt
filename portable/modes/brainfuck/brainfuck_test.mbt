///|
test "Brainfuck styles all eight instructions and ignores Unicode whitespace" {
  let state = @brainfuck.State::new()
  let tokens = state.tokenize_line("[]+-<>.,\u{a0}😀+")
  assert_eq(tokens.map(s => (s.start, s.end, s.style)), [
    (0, 1, Some("bracket")),
    (1, 2, Some("bracket")),
    (2, 3, Some("keyword")),
    (3, 4, Some("keyword")),
    (4, 5, Some("atom")),
    (5, 6, Some("atom")),
    (6, 7, Some("def")),
    (7, 8, Some("def")),
    (8, 9, None),
    (9, 11, Some("comment")),
    (11, 12, Some("comment")),
  ])
}

///|
test "Brainfuck comments carry past trailing whitespace onto an indented line" {
  let lines = @brainfuck.tokenize("#+ \r\n\n  +-\r+\n")
  assert_eq(lines.map(line => line.map(s => s.style)), [
    [Some("comment"), Some("comment"), None],
    [],
    [None, Some("comment"), Some("comment")],
    [Some("keyword")],
    [],
  ])
  let state = @brainfuck.State::new()
  ignore(state.tokenize_line("# "))
  assert_eq(state.tokenize_line("+")[0].style, Some("keyword"))
}
