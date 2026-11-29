///|
test "Properties spans keep Unicode scalars whole at UTF-16 offsets" {
  assert_eq(@properties.tokenize("k=😀x\r\nx:👩‍💻\n"), [
    [
      { start: 0, end: 1, style: Some("def"), },
      { start: 1, end: 2, style: None, },
      { start: 2, end: 4, style: Some("quote"), },
      { start: 4, end: 5, style: Some("quote"), },
    ],
    [
      { start: 0, end: 1, style: Some("def"), },
      { start: 1, end: 2, style: None, },
      { start: 2, end: 4, style: Some("quote"), },
      { start: 4, end: 5, style: Some("quote"), },
      { start: 5, end: 7, style: Some("quote"), },
    ],
    [],
  ])
}

///|
test "Properties preserves upstream continuation and INI section boundaries" {
  let state = @properties.State::new()
  assert_eq(state.tokenize_line("v:x\\"), [
    { start: 0, end: 1, style: Some("def"), },
    { start: 1, end: 2, style: None, },
    { start: 2, end: 3, style: Some("quote"), },
    { start: 3, end: 4, style: Some("quote"), },
  ])
  assert_eq(state.tokenize_line(""), [])
  assert_eq(state.tokenize_line("  y"), [
    { start: 0, end: 3, style: Some("quote"), },
  ])
  assert_eq(state.tokenize_line("  [a]#😀"), [
    { start: 0, end: 5, style: Some("header"), },
    { start: 5, end: 8, style: Some("comment"), },
  ])
  assert_eq(state.tokenize_line("[xy"), [
    { start: 0, end: 1, style: Some("header"), },
    { start: 1, end: 2, style: Some("def"), },
    { start: 2, end: 3, style: Some("def"), },
  ])
}

///|
#cfg(target="js")
test "isolated high surrogate from a JS editor slice preserves delimiters and EOL" {
  let high = @mode.StringStream::new("😀").next().unwrap()
  assert_eq(@properties.tokenize(" " + high + "=x\n" + high), [
    [
      { start: 0, end: 2, style: Some("def"), },
      { start: 2, end: 3, style: None, },
      { start: 3, end: 4, style: Some("quote"), },
    ],
    [{ start: 0, end: 1, style: Some("def"), }],
  ])
}
