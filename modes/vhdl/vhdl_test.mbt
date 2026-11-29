///|
fn styled(s : @vhdl.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "case-insensitive keywords, meta tokens and grouped operators" {
  let s = @vhdl.State::new()
  let got = styled(s, "ArChItEcTuRe core IS `define $v 12.x' =+:( --😀")
  for
    t in [
      ("ArChItEcTuRe", Some("keyword")),
      ("IS", Some("keyword")),
      ("`define", Some("meta")),
      ("$v", Some("meta")),
      ("12.x'", Some("number")),
      ("=+:(", Some("operator")),
      ("--😀", Some("comment")),
    ] {
    assert_true(got.contains(t))
  }
  assert_eq(@vhdl.tokenize("😀if")[0], [
    { start: 0, end: 2, style: Some("variable"), },
    { start: 2, end: 4, style: Some("variable"), },
  ])
}

///|
test "tab columns and bracket alignment survive physical line boundaries" {
  let s = @vhdl.State::new(indent_unit=3)
  ignore(s.tokenize_line("\t(foo", tab_size=4))
  assert_eq(s.indent(")"), 4)
  assert_eq(s.indent("bar"), 5)
  ignore(s.tokenize_line(")"))
  assert_eq(s.indent("bar"), 0)
}

///|
test "multiline string option retains the distinct quote styles and resumes VHDL" {
  let s = @vhdl.State::new(multi_line_strings=true)
  ignore(styled(s, "x := \"😀"))
  assert_eq(s.indent("next"), 0)
  let row = styled(s, "end\"; if '1'")
  assert_eq(row[0], ("end\"", Some("string-2")))
  assert_true(row.contains(("if", Some("keyword"))))
  assert_true(row.contains(("'1'", Some("string"))))
  let single = @vhdl.tokenize("\"open\nEND")
  assert_eq(single[1][0].style, Some("keyword"))
}
