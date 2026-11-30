///|
fn tokens(line : String) -> Array[(String, String?)] {
  @troff.tokenize_line(line).map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "requests and comments start at the beginning of a line" {
  for name in ["TH", "SH", "SS", "HP"] {
    let line = "." + name + " Title 😀"
    assert_eq(tokens(line), [(line, Some("quote"))])
  }
  for name in ["B", "I", "R"] {
    assert_eq(tokens("." + name + " bold"), [
      ("." + name + " ", Some("attribute")),
      ("bold", None),
    ])
  }
  for ctl in [".", "'"] {
    let line = ctl + "\\\" comment"
    assert_eq(tokens(line), [(line, Some("comment"))])
  }
  assert_eq(tokens(" .SH name"), [
    (" ", None),
    (".SH", None),
    (" ", None),
    ("name", None),
  ])
  assert_eq(tokens(".br"), [(".br", Some("attribute"))])
  assert_eq(tokens(".PPx"), [(".PP", Some("attribute")), ("x", None)])
  assert_eq(tokens(".Abc"), [(".Abc", Some("attribute"))])
  assert_eq(tokens("'word"), [("'word", None)])
}

///|
test "escape boundaries leave following troff text available" {
  for
    esc in [
      "\\fB", "\\fR", "\\fI", "\\u", "\\d", "\\%", "\\&", "\\s+12", "\\s-2--3", "\\(em",
      "\\*(Tm-2", "\\m[]", "\\m[紫😀]",
    ] {
    assert_eq(tokens(esc + "!"), [(esc, Some("string")), ("!", None)])
  }
  assert_eq(tokens("\\q"), [("\\", Some("string")), ("q", None)])
  assert_eq(tokens("\\"), [("\\", Some("string"))])
  assert_eq(tokens("\\m[red"), [("\\m[red", Some("string"))])
}

///|
test "document spans use source UTF-16 offsets and complete Unicode scalars" {
  assert_eq(@troff.tokenize("😀name\u{2003}𠮷\r\n.PP\r"), [
    [
      { start: 0, end: 6, style: None, },
      { start: 6, end: 7, style: None, },
      { start: 7, end: 9, style: None, },
    ],
    [{ start: 0, end: 3, style: Some("attribute"), }],
    [],
  ])
}

///|
test "raw troff preserves the editor cursor on shortened and rewound lines" {
  for
    (line, pos, end) in [
      ("x", -1, 1),
      ("x", -3, -2),
      (".SH", -1, 0),
      ("😀", -1, 0),
      (" x", -1, 0),
      ("", -1, 0),
      (".SH", 12, 12),
      ("x", 1, 1),
    ] {
    assert_eq(@troff.read_code_unit(line, pos, false), (end, None))
  }
}
