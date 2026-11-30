///|
fn tokens(state : @css.State, line : String) -> Array[(String, String?)] {
  state
  .tokenize_line(line, tab_size=4)
  .map(s => (line[s.start:s.end].to_owned(), s.style))
}

///|
test "selector, declaration, color length and case" {
  let s = @css.State::new()
  assert_eq(tokens(s, "#id .box:hover {"), [
    ("#id", Some("builtin")),
    (" ", None),
    (".box", Some("qualifier")),
    (":", None),
    ("hover", Some("variable-3")),
    (" ", None),
    ("{", None),
  ])
  assert_eq(tokens(s, "COLOR:ReD;"), [
    ("COLOR", Some("property")),
    (":", None),
    ("ReD", Some("keyword")),
    (";", None),
  ])
  assert_eq(tokens(s, "color:#01234;")[2], ("#01234", Some("atom error")))
  assert_eq(tokens(s, "color:#ABC0;")[2], ("#ABC0", Some("atom")))
  assert_eq(tokens(s, "bad -")[2], ("-", Some("undefined error")))
}

///|
test "four dialects distinguish variables, interpolation and at rules" {
  let scss = @css.State::new(dialect=Scss)
  assert_eq(tokens(scss, "$base:#fff;")[0], ("$base", Some("variable-2")))
  assert_eq(tokens(scss, "#{$base}"), [
    ("#{", None),
    ("$base", Some("variable-2")),
    ("}", None),
  ])
  let less = @css.State::new(dialect=Less)
  assert_eq(tokens(less, "@{color}"), [
    ("@{", None),
    ("color", Some("variable")),
    ("}", None),
  ])
  assert_eq(tokens(less, "@MEDIA screen")[0], ("@MEDIA", Some("def")))
  assert_eq(tokens(less, "@mediaX:12px")[0], ("@mediaX", Some("variable-2")))
  let gss = @css.State::new(dialect=Gss)
  assert_eq(tokens(gss, "@component wrong")[2], ("wrong", Some("error")))
  let css = @css.State::new()
  assert_eq(tokens(css, "@component wrong")[2], ("wrong", Some("tag")))
}

///|
test "URL continuations leave closing punctuation to the parser" {
  let s = @css.State::new(inline=true)
  ignore(tokens(s, "background:url(foo\\)"))
  assert_eq(tokens(s, "bar);"), [
    ("bar", Some("string")),
    (")", None),
    (";", None),
  ])
  ignore(tokens(s, "background:url(next"))
  assert_eq(tokens(s, ");color:red;"), [
    (")", None),
    (";", None),
    ("color", Some("property")),
    (":", None),
    ("red", Some("keyword")),
    (";", None),
  ])
  assert_eq(s.indent("next"), 0)
}

///|
test "contexts use indentation columns, multiline comments and aligned UTF-16 spans" {
  let s = @css.State::new(indent_unit=3, base=2)
  ignore(tokens(s, "\t@MEDIA (min-width:5px) {"))
  assert_eq(s.indent("body"), 7)
  assert_eq(s.indent("}"), 2)
  ignore(tokens(s, "\t\tbody {"))
  assert_eq(s.indent("color"), 11)
  let spans = @css.tokenize("/*\r\n\r😀*/𠮷\n")
  assert_eq(spans[1], [])
  assert_eq(spans[2], [
    { start: 0, end: 4, style: Some("comment"), },
    { start: 4, end: 6, style: None, },
  ])
  assert_eq(spans[3], [])
}

///|
test "progressive blank-line read completes a continued CSS string transition" {
  let state = @css.State::new()
  ignore(tokens(state, "a {"))
  ignore(tokens(state, "\"foo\\"))
  ignore(state.line_reader(@tokenizer.Line::new(""))(0))
  assert_eq(tokens(state, ": red;")[2], ("red", Some("keyword")))
}

///|
test "a raw CSS word clipped inside a surrogate pair is safe to encode" {
  let state = @css.State::new()
  ignore(state.tokenize_line("a{"))
  let words = []
  let (end, _) = state.read_raw("😀color:red", 1, 2, indentation=() => 0, lowercase=word => {
    words.push(@utf8.encode(word))
    word.to_lower()
  })
  assert_eq(end, 7)
  assert_eq(words, [@utf8.encode("�color")])
}

///|
test "only vocabulary MIME options supply completion words" {
  assert_true(@css.mime_words("valueKeywords").any(word => word == "absolute"))
  assert_eq(@css.mime_words("dialect").next(), None)
}
