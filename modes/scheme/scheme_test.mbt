///|
fn tokens(st : @scheme.State, line : String) -> Array[(String, String?)] {
  st
  .tokenize_line(line, tab_size=4)
  .map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "Scheme numbers preserve radix, exactness, ratios, complex forms and placeholders" {
  let s = @scheme.State::new()
  assert_eq(tokens(s, "1/2 +i -2 2##.# 1+2i 3@-2 #x#e-ff+fi #e#b101/10"), [
    ("1/2", Some("number")),
    (" ", None),
    ("+i", Some("number")),
    (" ", None),
    ("-2", Some("variable")),
    (" ", None),
    ("2##.#", Some("number")),
    (" ", None),
    ("1+2i", Some("number")),
    (" ", None),
    ("3@-2", Some("number")),
    (" ", None),
    ("#x#e-ff+fi", Some("number")),
    (" ", None),
    ("#e#b101/10", Some("number")),
  ])
}

///|
test "Scheme bracket indentation, comments and scalar-aligned spans" {
  let s = @scheme.State::new()
  ignore(s.tokenize_line("\t(define (λ x)", tab_size=4))
  assert_eq(s.indentation(), 6)
  assert_eq(tokens(s, "#;[😀] '(|x|)"), [
    ("#;", Some("comment")),
    ("[", Some("comment")),
    ("😀", Some("comment")),
    ("]", Some("comment")),
    (" ", None),
    ("'", Some("atom")),
    ("(", Some("atom")),
    ("|", Some("atom")),
    ("x|", Some("atom")),
    (")", Some("atom")),
  ])
  assert_eq(tokens(s, "#;)"), [("#;", Some("comment")), (")", Some("bracket"))])
  assert_eq(s.indentation(), 4)
  assert_eq(@scheme.tokenize("𠮷 λ\r\n")[0].map(t => (t.start, t.end)), [
    (0, 2),
    (2, 3),
    (3, 4),
  ])
}
