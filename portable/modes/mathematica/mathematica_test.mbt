///|
fn spans(
  s : @mathematica.State,
  line : String,
) -> Array[(Int32, Int32, String?)] {
  s.tokenize_line(line).map(t => (t.start, t.end, t.style))
}

///|
test "numbers, contexts, usage messages, patterns, slots and named characters" {
  let s = @mathematica.State::new()
  for
    (word, style) in [
      ("16^^ff.0``2*^+3", "number"),
      (".25``3.5", "number"),
      ("`Global`name`", "keyword"),
      ("f`ctx::usage", "meta"),
      ("f::error:", "string-2"),
      ("n__Integer", "variable-2"),
      ("k : {_Integer}", "variable-2"),
      ("_T", "variable-2"),
      ("##2", "variable-2"),
      ("#name", "variable-2"),
      ("\\[Gamma]", "variable-3"),
      ("In[24]", "atom"),
    ] {
    assert_eq(spans(s, word), [(0, word.length(), Some(style))], msg=word)
  }
  assert_eq(spans(s, "f::usageX"), [
    (0, 8, Some("meta")),
    (8, 9, Some("keyword")),
  ])
  assert_eq(spans(s, "x:=😀"), [
    (0, 1, Some("keyword")),
    (1, 2, Some("operator")),
    (2, 3, Some("operator")),
    (3, 5, Some("error")),
  ])
}

///|
test "nested comments and multiline strings with escapes" {
  let s = @mathematica.State::new()
  assert_eq(spans(s, "(* (* 😀"), [(0, 8, Some("comment"))])
  assert_eq(spans(s, "  *)*)x"), [
    (0, 2, None),
    (2, 6, Some("comment")),
    (6, 7, Some("keyword")),
  ])
  assert_eq(spans(s, "\"a\\\""), [(0, 4, Some("string"))])
  assert_eq(spans(s, ""), [])
  assert_eq(spans(s, " x\"+"), [
    (0, 1, None),
    (1, 3, Some("string")),
    (3, 4, Some("operator")),
  ])
  assert_eq(@mathematica.tokenize("(*\r\n*)\r").length(), 3)
}

///|
test "bare underscores are single operators, including before a supplementary scalar" {
  let s = @mathematica.State::new()
  assert_eq(spans(s, "___😀__T"), [
    (0, 1, Some("operator")),
    (1, 2, Some("operator")),
    (2, 3, Some("operator")),
    (3, 5, Some("error")),
    (5, 8, Some("variable-2")),
  ])
}

///|
test "a raw callback consumes one bare underscore or the entire named pattern" {
  let state = @mathematica.State::new()
  for pos in 0..<3 {
    assert_eq(state.read_token("___", pos), (pos + 1, Some("operator")))
  }
  assert_eq(state.read_token("___Integer", 0), (10, Some("variable-2")))
}

///|
test "bare underscore runs support repeated raw callbacks and replacing the line" {
  let state = @mathematica.State::new()
  let n = 16384
  let line = "_".repeat(n)
  for pos in 0..<n {
    assert_eq(state.read_token(line, pos), (pos + 1, Some("operator")))
  }
  for pos in -5..<-1 {
    assert_eq(state.read_token("____!", pos), (pos + 1, Some("operator")))
  }
  ignore(state.read_token("____", 0))
  assert_eq(state.read_token("___x", 1), (4, Some("variable-2")))
  ignore(state.read_token("____", 0))
  assert_eq(state.read_token("___", 1), (2, Some("operator")))
  assert_eq(state.read_token("___", 0), (1, Some("operator")))
}
