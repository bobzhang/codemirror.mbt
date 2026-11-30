///|
fn tokens(s : @ruby.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Ruby keywords, definitions, member access, operators and numeric precedence" {
  let s = @ruby.State::new()
  assert_eq(tokens(s, "def iffy(x)"), [
    ("def", Some("keyword")),
    (" ", None),
    ("iffy", Some("def")),
    ("(", None),
    ("x", Some("variable")),
    (")", None),
  ])
  assert_eq(s.indent("else"), Some(0))
  assert_eq(s.indent("elsewhere"), Some(2))
  assert_eq(tokens(s, "obj.class 0x1f 0128 3_.4_e-5 ->"), [
    ("obj", Some("variable")),
    (".", Some("operator")),
    ("class", Some("property")),
    (" ", None),
    ("0x1f", Some("number")),
    (" ", None),
    ("012", Some("number")),
    ("8", Some("number")),
    (" ", None),
    ("3_.4_e-5", Some("number")),
    (" ", None),
    ("->", Some("arrow")),
  ])
  assert_eq(tokens(s, "{:x => $12}"), [
    ("{", None),
    (":x", Some("atom")),
    (" ", None),
    ("=>", Some("operator")),
    (" ", None),
    ("$12", Some("variable-3")),
    ("}", None),
  ])
}

///|
test "scalar-aligned spans keep following Ruby identifier and interpolation semantics" {
  let s = @ruby.State::new()
  assert_eq(s.tokenize_line("?😀if").map(t => (t.start, t.end, t.style)), [
    (0, 3, Some("string")),
    (3, 5, Some("variable")),
  ])
  assert_eq(tokens(s, "%Q{😀#{X}z}"), [
    ("%Q{😀#{", Some("string")),
    ("X", Some("tag")),
    ("}z}", Some("string")),
  ])
  assert_eq(tokens(s, "/a#{X}/x"), [
    ("/a#{", Some("string-2")),
    ("X", Some("tag")),
    ("}/", Some("string-2")),
    ("x", Some("variable")),
  ])
  assert_eq(tokens(s, "n /= 2"), [
    ("n", Some("variable")),
    (" ", None),
    ("/", Some("operator")),
    ("=", Some("operator")),
    (" ", None),
    ("2", Some("number")),
  ])
}

///|
test "heredoc and column-aware indentation carry through incremental lines" {
  let s = @ruby.State::new(indent_unit=3)
  ignore(s.tokenize_line("\tif ok", tab_size=4))
  assert_eq(s.indent("else"), Some(4))
  assert_eq(s.indent("body"), Some(7))
  assert_eq(tokens(s, "<<-'END'"), [("<<-'END'", Some("string"))])
  assert_eq(s.indent("anything"), None)
  assert_eq(tokens(s, "  inside"), [("  inside", Some("string"))])
  assert_eq(tokens(s, " END+1"), [
    (" END", Some("string")),
    ("+", Some("operator")),
    ("1", Some("number")),
  ])
  assert_eq(tokens(s, "=begin"), [("=begin", Some("comment"))])
  assert_eq(tokens(s, " =end"), [(" =end", Some("comment"))])
  assert_eq(tokens(s, "=end"), [("=end", Some("comment"))])
  assert_eq(@ruby.tokenize("a\r\n\rb\n").map(l => l.length()), [1, 0, 1, 0])
}

///|
test "zero tab width uses the editor's eight-column default" {
  let s = @ruby.State::new()
  ignore(s.tokenize_line("\tif ready", tab_size=0))
  assert_eq(s.indent("end"), Some(8))
}

///|
test "a Ruby editor copy retains a shared pending interpolation flag" {
  let line = @tokenizer.Line::new("\"#@foo\"")
  let original = @ruby.State::new()
  let read = original.raw_line_reader(line)
  assert_eq(read(0, 0).0, 2)
  let copied = original.copy_for_editor().raw_line_reader(line)
  assert_eq(read(2, 2), (6, Some("variable-2")))
  assert_eq(copied(2, 2), (7, Some("string")))
}
