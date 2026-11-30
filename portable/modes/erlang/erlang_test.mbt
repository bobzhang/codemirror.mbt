///|
fn seq(s : @erlang.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "attributes, variable classes, arity references and module-qualified functions" {
  let s = @erlang.State::new()
  assert_eq(seq(s, "-spec f/2")[0], ("-spec", Some("def")))
  assert_eq(seq(s, ".")[0].1, None)
  assert_eq(seq(s, "- export")[0], ("- export", Some("attribute")))
  assert_eq(seq(s, ". erlang:put(X@Å, 1).")[2].1, Some("builtin"))
  assert_eq(seq(s, "foo:put(X)")[2].1, Some("tag"))
  assert_eq(seq(s, " m:is_atom(X)")[3].1, Some("property"))
  assert_eq(seq(s, "'value' / 12")[0], ("'value' / 1", Some("meta")))
  assert_eq(seq(s, "Å@x å@X ? MAC # Rec")[0], ("Å@x", Some("variable")))
  assert_eq(seq(s, "# Rec")[0], ("# Rec", Some("bracket")))
}

///|
test "numeric rollback, character escapes and longest operators" {
  let s = @erlang.State::new()
  assert_eq(seq(s, "12#Z 2# 1.2e-1 1.2e+")[0], ("12#Z", Some("number")))
  assert_eq(seq(s, "2#")[0], ("2", Some("number")))
  assert_eq(seq(s, "1.2e+")[0], ("1.2", Some("number")))
  for text in ["$\\123", "$\\xAB", "$\\x{12a}", "$\\^A", "$😀"] {
    assert_eq(seq(s, text)[0], (text, Some("number")))
  }
  assert_eq(seq(s, "$\\x{none")[0], ("$\\", Some("error")))
  assert_eq(seq(s, "=:=/=||")[0], ("=:=", Some("operator")))
  assert_eq(seq(s, "<<<<")[0], ("<<", None))
}

///|
test "multiline quoted atoms and strings keep scalar boundaries and suspend indentation" {
  let s = @erlang.State::new()
  ignore(s.tokenize_line("'open\\'"))
  assert_eq(s.indent_hint("end"), None)
  assert_eq(seq(s, "😀'")[0], ("😀'", Some("atom")))
  assert_eq(s.indent_hint("x"), Some(0))
  let lines = @erlang.tokenize("\"a𠮷\r\n\rnext\"\n")
  assert_eq(lines[0][0].end, 4)
  assert_eq(lines[2][0].style, Some("string"))
  assert_eq(lines[3], [])
}

///|
test "raw indentation hints track tabs and bracket columns" {
  let s = @erlang.State::new(indent_unit=3)
  ignore(s.tokenize_line("\tfoo(", tab_size=4))
  assert_eq(s.indent_hint("new"), Some(8))
  assert_eq(s.indent_hint(")"), Some(7))
  ignore(s.tokenize_line("a,"))
  assert_eq(s.indent_hint("next"), Some(8))
}

///|
test "character literals preserve both editor stack transitions under one scalar span" {
  let s = @erlang.State::new()
  assert_eq(seq(s, "$😀"), [("$😀", Some("number"))])
  assert_eq(s.indent_hint(","), Some(2))
}
