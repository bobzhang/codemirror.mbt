///|
fn tokens(
  source : String,
  dialect~ : @python.Dialect = Python3,
) -> Array[(String, String?)] {
  @python.State::new(dialect~)
  .tokenize_line(source)
  .map(s => (source[s.start:s.end].to_owned(), s.style))
}

///|
test "Python 2, Python 3 and Cython word rules use the right boundaries" {
  assert_eq(tokens("if𠮷 self.name None"), [
    ("if", Some("keyword")),
    ("𠮷", Some("variable")),
    (" ", None),
    ("self", Some("variable-2")),
    (".", None),
    ("name", Some("property")),
    (" ", None),
    ("None", Some("keyword")),
  ])
  assert_eq(tokens("print𠮷 None", dialect=Python2), [
    ("print", Some("keyword")),
    ("𠮷", Some("error")),
    (" ", None),
    ("None", Some("builtin")),
  ])
  assert_eq(tokens("cdef", dialect=Cython), [("cdef", Some("keyword"))])
  assert_eq(tokens("cdef"), [("cdef", Some("variable"))])
}

///|
test "successive numeric alternatives preserve exponent, suffix and operator boundaries" {
  assert_eq(tokens("1.2_3.4j 15e-2L 0b10 . .. ..."), [
    ("1.2_3.4j", Some("number")),
    (" ", None),
    ("15e-2L", Some("number")),
    (" ", None),
    ("0b10", Some("number")),
    (" ", None),
    (".", None),
    (" ", None),
    (".", None),
    (".", None),
    (" ", None),
    ("...", Some("operator")),
  ])
}

///|
test "f-strings resume the outer tokenizer after nested expressions and escaped braces" {
  assert_eq(tokens("f'{{{x + f\"{1}\"}}}'"), [
    ("f'{{", Some("string")),
    ("{", None),
    ("x", Some("variable")),
    (" ", None),
    ("+", Some("operator")),
    (" ", None),
    ("f\"", Some("string")),
    ("{", None),
    ("1", Some("number")),
    ("}", None),
    ("\"", Some("string")),
    ("}", None),
    ("}}", Some("string")),
    ("'", Some("string")),
  ])
  let s = @python.State::new(single_line_string_errors=true)
  assert_eq(s.tokenize_line("'open")[0].style, Some("error"))
  assert_eq(s.tokenize_line("end'")[0].style, Some("string"))
}

///|
test "a multi-line literal retains UTF-16 spans across each line break" {
  let lines = @python.tokenize("v='''😀\r\n\r𠮷'''\n")
  assert_eq(lines[0][2], { start: 2, end: 7, style: Some("string"), })
  assert_eq(lines[1], [])
  assert_eq(lines[2], [{ start: 0, end: 5, style: Some("string"), }])
  assert_eq(lines[3], [])
}

///|
test "escaped supplementary characters end single-line strings normally" {
  let s = @python.State::new()
  assert_eq(s.tokenize_line("'abc\\😀"), [
    { start: 0, end: 7, style: Some("string"), },
  ])
  assert_eq(s.tokenize_line("print")[0].style, Some("builtin"))
  let strict = @python.State::new(single_line_string_errors=true)
  assert_eq(strict.tokenize_line("f'abc\\😀")[0].style, Some("error"))
}

///|
test "Python's indentation stack marks inconsistent dedents in the highlighted source" {
  let s = @python.State::new(indent_unit=2)
  ignore(s.tokenize_line("if ready:"))
  ignore(s.tokenize_line("\twork()", tab_size=4))
  let line = s.tokenize_line("   else:")
  assert_eq(line[0].style, None)
  assert_eq(line[1].style, Some("keyword error"))
}

///|
test "a Python reader entering the low surrogate still sees a nonempty token" {
  let st = @python.State::new()
  let read = st.line_reader(@tokenizer.Line::new("😀@name", start=1))
  assert_eq(read(1), (2, Some("variable")))
  assert_eq(read(2), (3, Some("operator")))
  assert_eq(read(3), (7, Some("variable")))
}
