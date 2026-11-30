///|
fn spans(line : String) -> Array[(Int32, Int32, String?)] {
  @fcl.State::new().tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "number prefixes, incomplete exponents and operator runs" {
  assert_eq(spans("004 07 .2E-3 1e-"), [
    (0, 3, Some("number")),
    (3, 4, None),
    (4, 5, Some("number")),
    (5, 6, Some("number")),
    (6, 7, None),
    (7, 12, Some("number")),
    (12, 13, None),
    (13, 14, Some("number")),
    (14, 15, Some("variable")),
    (15, 16, Some("operator")),
  ])
  assert_eq(spans("0xAF:=/.9"), [
    (0, 4, Some("number")),
    (4, 7, Some("operator")),
    (7, 9, Some("number")),
  ])
}

///|
test "identifier continuations include Unicode code units and the Kelvin sign folds to k" {
  assert_eq(spans("FUNCTION_BLOCK $𠮷 {😀"), [
    (0, 14, Some("keyword")),
    (14, 15, None),
    (15, 18, Some("variable")),
    (18, 19, None),
    (19, 22, Some("variable")),
  ])
  assert_eq(spans("NaN")[0].2, Some("atom"))
  assert_eq(spans("IF")[0].2, Some("keyword"))
}

///|
test "mixed comment delimiters close across lines and line comments also allow (/" {
  let s = @fcl.State::new()
  ignore(s.tokenize_line("FUZZIFY"))
  ignore(s.tokenize_line("(* open"))
  assert_eq(s.indent("x"), 0)
  let close = s.tokenize_line(" */ TERM")
  assert_eq(close[0].style, None)
  assert_eq(close[1].style, Some("comment"))
  assert_eq(close[3].style, Some("keyword"))
  assert_eq(s.indent("x"), 2)
  let txt = @fcl.tokenize("/*\r\n\r*)😀\n(/rest")
  assert_eq(txt[1], [])
  assert_eq(txt[2], [
    { start: 0, end: 2, style: Some("comment"), },
    { start: 2, end: 4, style: Some("variable"), },
  ])
  assert_eq(txt[3][0].style, Some("comment"))
}

///|
test "nested blocks use tab columns and retain upstream closing-text matching" {
  let s = @fcl.State::new(indent_unit=3, base=4)
  assert_eq(s.indent("normal"), 4)
  ignore(s.tokenize_line("\tFUZZIFY item", tab_size=4))
  assert_eq(s.indent("end_fuzzify"), 4)
  assert_eq(s.indent("END_FUZZIFY"), 5)
  ignore(s.tokenize_line("  VAR_INPUT", tab_size=4))
  ignore(s.tokenize_line("    x", tab_size=4))
  assert_eq(s.indent("end_var"), 2)
  assert_eq(s.indent("x"), 5)
  ignore(s.tokenize_line("END_VAR"))
  assert_eq(s.indent("x"), 5)
}

///|
test "the editor copy observes alignment resolved later on the same line" {
  let original = @fcl.State::new()
  ignore(original.tokenize_line("FUZZIFY"))
  let copy = original.copy_for_editor()
  assert_eq(copy.indent("x"), 2)
  ignore(original.read_token("FUZZIFY x", 8, false, () => 0, () => 8, _ => "x"))
  assert_eq(copy.indent("x"), 1)
}
