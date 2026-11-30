///|
fn tokens(
  state : @coffeescript.State,
  line : String,
) -> Array[(String, String?)] {
  state
  .tokenize_line(line, tab_size=4)
  .map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "ranges, assignments, constants and property precedence" {
  let s = @coffeescript.State::new()
  assert_eq(tokens(s, "1..4 or= off"), [
    ("1..4", Some("number")),
    (" ", None),
    ("or=", Some("operator")),
    (" ", None),
    ("off", Some("atom")),
  ])
  assert_eq(tokens(s, "obj.if @0 @prop"), [
    ("obj", Some("variable")),
    (".", Some("punctuation")),
    ("if", Some("property")),
    (" ", None),
    ("@", Some("keyword")),
    ("0", Some("number")),
    (" ", None),
    ("@prop", Some("property")),
  ])
  assert_eq(tokens(s, "instanceof$foo")[0], ("instanceof", Some("operator")))
}

///|
test "multiline strings, regex literals and comments each resume their own tokenizer" {
  let s = @coffeescript.State::new()
  assert_eq(tokens(s, "x / y")[2], ("/", Some("operator")))
  assert_eq(tokens(s, "/ab/")[0], ("/ab/", Some("string-2")))
  assert_eq(tokens(s, "'''😀"), [("'''😀", Some("string"))])
  assert_eq(tokens(s, "'''yes"), [
    ("'''", Some("string")),
    ("yes", Some("atom")),
  ])
  assert_eq(tokens(s, "###𠮷"), [("###𠮷", Some("comment"))])
  assert_eq(tokens(s, "end### #done"), [
    ("end###", Some("comment")),
    (" ", None),
    ("#done", Some("comment")),
  ])
  let strict = @coffeescript.State::new(single_line_string_errors=true)
  assert_eq(tokens(strict, "///abc\\😀")[0].1, Some("error"))
  assert_eq(tokens(strict, "end///")[0].1, Some("error"))
  assert_eq(tokens(strict, "yes")[0].1, Some("atom"))
}

///|
test "bracket alignment uses tab columns and function bodies use block offsets" {
  let s = @coffeescript.State::new(indent_unit=3)
  ignore(tokens(s, "f = ->"))
  assert_eq(s.indent("body"), 3)
  ignore(tokens(s, "\tcall(value,"))
  assert_eq(s.indent("next"), 9)
  assert_eq(s.indent(")"), 8)
  assert_eq(s.indent("  )"), 8)
  assert_eq(s.indent("\t  )"), 8)
  ignore(tokens(s, "\t)"))
  assert_eq(s.indent("body"), 0)
}

///|
test "supplementary fallback characters span one scalar across line endings" {
  let ls = @coffeescript.tokenize("😀x\r\n\r𠮷\n")
  assert_eq(ls[0], [
    { start: 0, end: 2, style: Some("error"), },
    { start: 2, end: 3, style: Some("variable"), },
  ])
  assert_eq(ls[1], [])
  assert_eq(ls[2], [{ start: 0, end: 2, style: Some("error"), }])
  assert_eq(ls[3], [])
}

///|
test "raw token slices preserve signed and split-scalar editor classification" {
  let state = @coffeescript.State::new()
  let read = state.raw_line_reader(@tokenizer.Line::new("😀"))
  assert_eq(read(0, 0), (1, Some("error")))
  assert_eq(read(1, 1), (2, Some("error")))
  assert_eq(state.indent("x"), 0)
}

///|
test "a held start can read the token prefix before a fragment" {
  let state = @coffeescript.State::new()
  let read = state.raw_line_reader(@tokenizer.Line::new("x(").segment(1, 2))
  assert_eq(read(-1, 0).0, 1)
  assert_eq(state.indent("next"), 0)
}
