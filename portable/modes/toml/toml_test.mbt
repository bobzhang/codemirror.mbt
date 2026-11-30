///|
fn spans(state : @toml.State, line : String) -> Array[(Int32, Int32, String?)] {
  state.tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "table headers, incomplete tables and literal prefixes" {
  let s = @toml.State::new()
  assert_eq(spans(s, "[[😀]]"), [(0, 6, Some("atom"))])
  assert_eq(spans(s, "[open"), [(0, 5, Some("property"))])
  assert_eq(spans(s, "d=1979-05-27T07:32:00Z"), [
    (0, 1, Some("property")),
    (1, 2, None),
    (2, 22, Some("atom")),
  ])
  assert_eq(spans(s, "v=-12.5true😀"), [
    (0, 1, Some("property")),
    (1, 2, None),
    (2, 7, Some("number")),
    (7, 11, Some("atom")),
    (11, 13, None),
  ])
}

///|
test "nested arrays, escaped quotes and empty lines carry state" {
  let s = @toml.State::new()
  assert_eq(spans(s, "a=[["), [
    (0, 1, Some("property")),
    (1, 2, None),
    (2, 3, Some("bracket")),
    (3, 4, Some("bracket")),
  ])
  assert_eq(spans(s, "\"\\\"😀"), [(0, 5, Some("string"))])
  assert_eq(spans(s, ""), [])
  assert_eq(spans(s, "x\"]]#"), [
    (0, 2, Some("string")),
    (2, 3, Some("bracket")),
    (3, 4, Some("bracket")),
    (4, 5, Some("comment")),
  ])
  assert_eq(spans(s, "x"), [(0, 1, Some("property"))])
}

///|
test "opening quotes precede the start-of-line reset, strings always advance" {
  let s = @toml.State::new()
  ignore(s.tokenize_line("v=1"))
  assert_eq(spans(s, "'q'"), [(0, 3, Some("string"))])
  assert_eq(spans(s, "a='\u{2028}x'"), [
    (0, 1, Some("property")),
    (1, 2, None),
    (2, 6, Some("string")),
  ])
  assert_eq(@toml.tokenize("x\r\n\r").length(), 3)
}

///|
test "negative editor cursor while continuing a quote" {
  let state = @toml.State::new()
  ignore(state.read_code_unit("'", 0, 0))
  assert_eq(state.read_code_unit("x'", -1, 0), (2, Some("property string")))
  assert_eq(state.read_code_unit("a", 0, 0), (1, Some("property")))
}
