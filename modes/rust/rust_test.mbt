///|
fn styled(state : @rust.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Rust definitions, literals, raw hashes and numeric suffixes" {
  let s = @rust.State::new()
  let r = styled(s, "fn f() { let mut x = 0xffu16 + 2.5e-3f32; let mut; }")
  for
    token in [
      ("fn", Some("keyword")),
      ("f", Some("def")),
      ("let mut", Some("keyword")),
      ("x", Some("def")),
      ("0xffu16", Some("number")),
      ("2.5e-3f32", Some("number")),
      ("mut", Some("def")),
    ] {
    assert_true(r.contains(token))
  }
  let literals = styled(s, "'x' b'\\n' '\\u{01f600}' br###\"😀\"#")
  for
    token in [
      ("'x'", Some("string-2")),
      ("b'\\n'", Some("string-2")),
      ("'\\u{01f600}'", Some("string-2")),
      ("br###\"", Some("string")),
      ("😀", Some("string")),
      ("\"#", Some("string")),
    ] {
    assert_true(literals.contains(token))
  }
}

///|
test "indentation and comment states survive across physical lines" {
  let s = @rust.State::new(indent_unit=3)
  ignore(s.tokenize_line("\tfn x() {", tab_size=4))
  assert_eq(s.indent("x"), Some(7))
  assert_eq(s.indent("}"), Some(0))
  ignore(styled(s, "/* comment"))
  assert_eq(s.indent("x"), None)
  let r = styled(s, "\u{2028}*/ true")
  assert_true(r.contains(("true", Some("builtin"))))
  assert_eq(s.indent("x"), Some(7))
}

///|
test "escaped JS line separators and astral characters make progress inside strings" {
  let s = @rust.State::new()
  let r = styled(s, "\"\\\u{2028}😀\"")
  assert_eq(r.map(x => x.0).iter().join(""), "\"\\\u{2028}😀\"")
  assert_true(r.iter().all(x => x.1 == Some("string")))
  assert_eq(@rust.tokenize("r\"a\r\n\r\"\n").length(), 4)
}

///|
test "greedy attributes end at the last bracket before a JS line separator" {
  let s = @rust.State::new()
  let a = styled(s, "#[a] #[b]\u{2028} #[c]")
  assert_true(a.contains(("#[a] #[b]", Some("meta"))))
  assert_true(a.contains(("#[c]", Some("meta"))))
  assert_false(styled(s, "#[x\u{2029}]").iter().any(t => t.1 == Some("meta")))
}

///|
test "a separator bounds each attribute before an unrelated raw string" {
  let s = @rust.State::new()
  let body = "x".repeat(262144)
  let tokens = styled(s, "#[x]\u{2028}".repeat(1000) + "r\"" + body + "\"")
  assert_eq(tokens.iter().filter(t => t.1 == Some("meta")).count(), 1000)
  assert_true(tokens.contains((body, Some("string"))))
}
