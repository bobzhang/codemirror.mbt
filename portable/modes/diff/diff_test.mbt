///|
test "upstream Diff styles, trailing whitespace, and line endings" {
  assert_eq(@diff.tokenize("+😀 \t\r\n-x\r@@\n  \nplain \n"), [
    [
      { start: 0, end: 3, style: Some("positive"), },
      { start: 3, end: 5, style: Some("error positive"), },
    ],
    [{ start: 0, end: 2, style: Some("negative"), }],
    [{ start: 0, end: 2, style: Some("meta"), }],
    [{ start: 0, end: 2, style: Some("error"), }],
    [
      { start: 0, end: 5, style: None, },
      { start: 5, end: 6, style: Some("error"), },
    ],
    [],
  ])
  assert_eq(@diff.tokenize_line("+ x \u{2028}"), [
    { start: 0, end: 5, style: Some("positive"), },
  ])
}

///|
test "embedded diff cursor at a logical start in trailing whitespace" {
  assert_eq(@diff.step_cursor("x  ", 1, sol=true), (1, None))
  assert_eq(@diff.step_cursor("x  ", 2, sol=true), (1, None))
  assert_eq(@diff.step_cursor("x  ", 2, sol=false), (3, Some("error")))
}
