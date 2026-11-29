///|
fn tokens(s : @ebnf.State, text : String) -> Array[(String, String?)] {
  s.tokenize_line(text).map(t => (text[t.start:t.end].to_owned(), t.style))
}

///|
test "grammar rules, character classes, ordered operators and code-point boundaries" {
  let s = @ebnf.State::new()
  assert_eq(tokens(s, "lhs : [] [ab]"), [
    ("lhs", Some("def")),
    (" ", None),
    (":", Some("operator")),
    (" ", None),
    ("[", Some("bracket")),
    ("]", Some("bracket")),
    (" ", None),
    ("[", Some("bracket")),
    ("ab", Some("operator")),
    ("]", Some("bracket")),
  ])
  assert_eq(tokens(s, "//"), [("/", Some("atom")), ("/", Some("atom"))])
  assert_eq(tokens(s, "$$ $12 <<RULE>> 😀"), [
    ("$$", Some("builtin")),
    (" ", None),
    ("$12", Some("variable-3")),
    (" ", None),
    ("<<RULE>>", Some("builtin")),
    (" ", None),
    ("😀", None),
  ])
  assert_eq(tokens(s, "returning foo("), [
    ("return", Some("operator")),
    ("ing", Some("variable-2")),
    (" ", None),
    ("foo", Some("variable")),
    ("(", Some("bracket")),
  ])
}

///|
test "multiline quotes and both comment forms resume through Unicode line separators" {
  let s = @ebnf.State::new()
  assert_eq(tokens(s, "\"start"), [("\"start", Some("property string"))])
  assert_eq(tokens(s, "\u2028😀\\\"\""), [
    ("\u2028😀\\\"\"", Some("property string")),
  ])
  assert_eq(tokens(s, "(*start"), [("(*start", Some("comment"))])
  assert_eq(tokens(s, "\u2029x*)/*a*/"), [
    ("\u2029x*)", Some("comment")),
    ("/*a*/", Some("comment")),
  ])
  assert_eq(@ebnf.tokenize("a\r\n\rb\n").map(l => l.length()), [1, 0, 1, 0])
}

///|
test "JavaScript action blocks share its incremental scope and nested brace depth" {
  let js = @javascript.State::new()
  let s = @ebnf.State::new(braces_mode=source => js.line_reader(source))
  let first = tokens(s, "calc: { function f(arg) {")
  assert_true(first.contains(("{", Some("matchingbracket"))))
  assert_true(first.contains(("function", Some("keyword"))))
  assert_true(first.contains(("arg", Some("def"))))
  let next = tokens(s, "  return arg; } } next: rule")
  assert_true(next.contains(("arg", Some("variable-2"))))
  assert_true(next.contains(("}", Some("matchingbracket"))))
  assert_true(next.contains(("next", Some("def"))))
}

///|
test "standalone child may transition without consuming before a styled token" {
  let mut first = true
  let s = @ebnf.State::new(braces_mode=_ => {
    pos => {
      if first {
        first = false
        (pos, None)
      } else {
        (pos + 1, None)
      }
    }
  })
  assert_eq(tokens(s, "{}"), [
    ("{", Some("matchingbracket")),
    ("}", Some("matchingbracket")),
  ])
}
