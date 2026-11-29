///|
fn tokens(s : @nsis.State, text : String) -> Array[(String, String?)] {
  s.tokenize_line(text).map(t => (text[t.start:t.end].to_owned(), t.style))
}

///|
test "commands absorb leading whitespace while atoms and compound builtins do not" {
  let s = @nsis.State::new()
  assert_eq(tokens(s, "\tMeSSageBox MB_OK X-86-AnSi UN.Directory normal"), [
    ("\tMeSSageBox", Some("keyword")),
    (" ", None),
    ("MB_OK", Some("atom")),
    (" ", None),
    ("X-86-AnSi", Some("builtin")),
    (" ", None),
    ("UN.Directory", Some("builtin")),
    (" ", None),
    ("normal", Some("atom")),
  ])
  assert_eq(tokens(s, "!macroend"), [("!macroend", Some("keyword"))])
  assert_eq(tokens(s, "zzgoto"), [
    ("z", None),
    ("z", None),
    ("goto", Some("keyword")),
  ])
}

///|
test "preprocessor and LogicLib preserve distinct token and indentation precedence" {
  let s = @nsis.State::new(indent_unit=3)
  ignore(s.tokenize_line("\tFunction", tab_size=0))
  assert_eq(s.indent(""), 11)
  ignore(s.tokenize_line("  !macro"))
  assert_eq(s.indent(""), 11)
  assert_eq(s.indent(" !macroend"), 0)
  ignore(s.tokenize_line(" !macroend"))
  assert_eq(s.indent(""), 11)
  assert_eq(tokens(s, "  ${If}"), [
    (" ", None),
    (" ", None),
    ("${If}", Some("variable-2")),
  ])
  assert_eq(s.indent(""), 5)
  assert_eq(s.indent("${GetSize} FunctionEnd"), 0)
  assert_eq(s.indent(" ${GetSize}"), 5)
  assert_eq(tokens(s, "${IsWin2008R2}"), [("${IsWin2008R2}", Some("variable"))])
  assert_eq(s.indent(""), 11)
  ignore(s.tokenize_line("FunctionEnd"))
  assert_eq(s.indent(""), 0)
}

///|
test "raw number and escape rules retain scalar-aligned UTF-16 spans" {
  let s = @nsis.State::new()
  assert_eq(tokens(s, "12😀3"), [
    ("12😀", Some("number")),
    ("3", Some("number")),
  ])
  assert_eq(tokens(s, "-0xa,f,+"), [
    ("-0xa,f,", Some("number")),
    ("+", Some("operator")),
  ])
  assert_eq(tokens(s, "'a\\\u2028b'"), [
    ("'a", Some("string")),
    ("\\", None),
    ("\u2028", None),
    ("b", None),
    ("'", Some("string")),
  ])
  assert_eq(tokens(s, "$R0.a ${!-a} $(a:b)"), [
    ("$R0.a", Some("variable")),
    (" ", None),
    ("${!-a}", Some("variable-2")),
    (" ", None),
    ("$(a:b)", Some("variable-3")),
  ])
}

///|
test "block comments resume across line separators without stalling" {
  let s = @nsis.State::new()
  ignore(s.tokenize_line("Function"))
  assert_eq(tokens(s, "/*😀"), [
    ("/*", Some("comment")),
    ("😀", Some("comment")),
  ])
  assert_eq(s.indent("FunctionEnd"), 2)
  assert_eq(tokens(s, "\u2028x*/#e"), [
    ("\u2028", Some("comment")),
    ("x*/", Some("comment")),
    ("#e", Some("comment")),
  ])
  assert_eq(s.indent("FunctionEnd"), 0)
  assert_eq(@nsis.tokenize("/*\r\n\r*/\n").map(l => l.length()), [1, 0, 1, 0])
}

///|
test "a failed whitespace-prefixed command retains one callback per unit" {
  let spans = @nsis.State::new().tokenize_line(" ".repeat(4000) + "😀")
  assert_eq(spans.length(), 4001)
  assert_eq(spans[4000].start, 4000)
  assert_eq(spans[4000].end, 4002)
}
