///|
fn tokens(state : @ecl.State, line : String) -> Array[(String, String?)] {
  state.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "preprocessor lines, suffixed data types, dictionary precedence and unknown words" {
  let s = @ecl.State::new()
  assert_eq(tokens(s, "  #define x"), [
    ("  ", None),
    ("#define x", Some("meta")),
  ])
  assert_eq(tokens(s, "IF(STRING12_3, abc)"), [
    ("IF", Some("keyword")),
    ("(", None),
    ("STRING12_3", Some("variable-3")),
    (",", None),
    (" ", None),
    ("abc", None),
    (")", None),
  ])
  assert_eq(tokens(s, "x #x"), [("x", None), (" ", None), ("#x", None)])
  assert_eq(tokens(s, "😀x"), [("😀x", None)])
}

///|
test "continued comments keep line-start directives and trailing escapes carry strings" {
  let s = @ecl.State::new()
  assert_eq(tokens(s, "/* 😀"), [("/* 😀", Some("comment"))])
  assert_eq(tokens(s, "*/#x"), [("*/", Some("comment")), ("#x", Some("meta"))])
  assert_eq(tokens(s, "'a\\"), [("'a\\", Some("string"))])
  assert_eq(tokens(s, ""), [])
  assert_eq(tokens(s, " x' +"), [
    (" ", None),
    ("x'", Some("string")),
    (" ", None),
    ("+", Some("operator")),
  ])
}
