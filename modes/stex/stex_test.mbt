///|
fn tokens(s : @stex.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "TeX command arguments keep their ordinal and nested group style" {
  let s = @stex.State::new()
  assert_eq(tokens(s, "\\importmodule[A]{B}"), [
    ("\\importmodule", Some("tag")),
    ("[", Some("bracket")),
    ("A", Some("string")),
    ("]", Some("bracket")),
    ("{", Some("bracket")),
    ("B", Some("builtin")),
    ("}", Some("bracket")),
  ])
  assert_eq(tokens(s, "\\ref{{😀x}}"), [
    ("\\ref", Some("tag")),
    ("{", Some("bracket")),
    ("{", Some("bracket")),
    ("😀", Some("atom")),
    ("x", Some("atom")),
    ("}", Some("bracket")),
    ("}", Some("bracket")),
  ])
}

///|
test "TeX math delimiters, control characters and fractions" {
  let s = @stex.State::new()
  assert_eq(tokens(s, "$a_1+.5$"), [
    ("$", Some("keyword")),
    ("a", Some("variable-2")),
    ("_", Some("tag")),
    ("1", Some("number")),
    ("+", None),
    (".5", Some("number")),
    ("$", Some("keyword")),
  ])
  assert_eq(tokens(s, "\\[x\\]"), [
    ("\\[", Some("keyword")),
    ("x", Some("variable-2")),
    ("\\]", Some("keyword")),
  ])
  let math = @stex.State::new(in_math_mode=true)
  assert_eq(tokens(math, "\\alpha12. 😀"), [
    ("\\alpha", Some("tag")),
    ("12.", Some("number")),
    (" ", None),
    ("😀", Some("error")),
  ])
  assert_eq(tokens(math, ""), [])
  assert_eq(tokens(math, "x"), [("x", None)])
}

///|
test "empty TeX lines reset pending command arguments" {
  let s = @stex.State::new()
  ignore(s.tokenize_line("\\usepackage{a"))
  ignore(s.tokenize_line(""))
  assert_eq(tokens(s, "b}"), [("b", None), ("}", Some("error"))])
  assert_eq(@stex.tokenize("a\r\nb\n").length(), 3)
}
