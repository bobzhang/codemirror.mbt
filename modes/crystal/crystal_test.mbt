///|
fn tokens(st : @crystal.State, line : String) -> Array[(String, String?)] {
  st.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Crystal keyword boundaries, declaration followers, numeric and symbol forms" {
  let st = @crystal.State::new()
  assert_eq(tokens(st, "abstract def value?")[4], ("value?", Some("def")))
  assert_eq(tokens(st, "class !")[2], ("!", Some("operator")))
  for
    (line, first, style) in [
      ("ifλ", "ifλ", "keyword"),
      ("false?", "false?", "atom"),
      ("name!:", "name!:", "atom"),
      (":[]= ", ":[]=", "atom"),
      ("@@slot", "@@slot", "variable-2"),
      ("0x12_FfG", "0x12_Ff", "number"),
      ("0.12", "0", "number"),
      ("12_0.1e-2", "12_0.1e-2", "number"),
      ("<>=", "<>=", "operator"),
      ("'\\t'", "'\\", "atom"),
      ("%macro", "%macro", "meta"),
    ] {
    assert_eq(tokens(st, line)[0], (first, Some(style)))
  }
  assert_eq(st.tokenize_line("😀A")[0].end, 3)
}

///|
test "quotes, percent forms, macros and heredocs hand off without splitting scalars" {
  let st = @crystal.State::new()
  assert_eq(tokens(st, "\"a#{x}b\"").map(t => t.0), [
    "\"a", "#{", "x", "}", "b\"",
  ])
  assert_eq(tokens(st, "%q(a#{x})")[0], ("%q(a#{x})", Some("string")))
  assert_eq(tokens(st, "%r😀x😀end")[0], ("%r😀x😀", Some("string-2")))
  assert_eq(tokens(st, "<<-'END'")[0].1, Some("string"))
  assert_eq(tokens(st, " #{x}")[0], (" #{x}", Some("string")))
  assert_eq(tokens(st, " END tail")[0], (" END", Some("string")))
  let macro_tokens = tokens(st, "{% if x %}")
  assert_eq(macro_tokens[0], ("{%", Some("meta")))
  assert_eq(macro_tokens.last().unwrap(), ("%}", Some("meta")))
  assert_eq(@crystal.tokenize("end\r\n\r").length(), 3)
}
