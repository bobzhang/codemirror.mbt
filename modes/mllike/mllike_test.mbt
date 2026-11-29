///|
fn style(dialect : @mllike.Dialect, word : String) -> String? {
  @mllike.State::new(dialect~).tokenize_line(word)[0].style
}

///|
test "dialect vocabularies, slash comments and document-specific overrides" {
  assert_eq(style(OCaml, "int"), Some("type"))
  assert_eq(style(FSharp, "int"), Some("builtin"))
  assert_eq(style(SML, "abstype"), Some("keyword"))
  assert_eq(style(ML, "abstype"), Some("variable"))
  assert_eq(style(OCaml, "// comment"), None)
  assert_eq(style(FSharp, "// comment"), Some("comment"))
  assert_eq(style(SML, "// comment"), Some("comment"))
  let custom = @mllike.State::new(extra_words={ "let": "atom", "𠮷": "def" })
  assert_eq(custom.tokenize_line("𠮷")[0], {
    start: 0,
    end: 2,
    style: Some("def"),
  })
  assert_eq(custom.tokenize_line("let")[0].style, Some("atom"))
  assert_eq(style(OCaml, "let"), Some("keyword"))
}

///|
test "numeric prefixes can continue into another radix or decimal branch" {
  let st = @mllike.State::new()
  for src in ["0b10xA0o7", "0b1023_4.5e+-6", "0xE_.2", "9E+-", "123_", "0o"] {
    assert_eq(st.tokenize_line(src), [
      { start: 0, end: src.length(), style: Some("number"), },
    ])
  }
  assert_eq(st.tokenize_line("0o78")[0].end, 3)
}

///|
test "nested comment delimiters, overlapping pairs and (*) as an operator" {
  let st = @mllike.State::new()
  assert_eq(st.tokenize_line("(*)").map(s => s.style), [
    None,
    Some("operator"),
    None,
  ])
  ignore(st.tokenize_line("(* open (* inner"))
  assert_eq(st.tokenize_line(" *) let")[1].style, Some("comment"))
  let close = st.tokenize_line("*)let")
  assert_eq(close[0].style, Some("comment"))
  assert_eq(close[1].style, Some("keyword"))
  assert_eq(st.tokenize_line("(* (*) *)let")[1].style, Some("keyword"))
}

///|
test "long strings, quoted strings, labels, Unicode words and blank lines" {
  let parts = @mllike.tokenize(
    "{|start\r\n\r😀|} ~x `Y\n\"a\\\"\n  𠮷\" >> a\u{2028}b",
  )
  assert_eq(parts[1], [])
  assert_eq(parts[2][0], { start: 0, end: 4, style: Some("string"), })
  assert_eq(parts[2][2].style, Some("variable-2"))
  assert_eq(parts[2][4].style, Some("quote"))
  assert_eq(parts[4][1], { start: 2, end: 5, style: Some("string"), })
  assert_eq(parts[4].last().unwrap().style, Some("variable"))
}
