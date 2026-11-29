// Expected tokens and indentation come from CodeMirror 5's Go mode and
// StringStream at 9b4f0603 (the upstream revision used by CI).

///|
fn go_state() -> &@mode.ModeState {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=2, tab_size=4),
    @mode.ModeSpec::new("text/x-go"),
  )
  @mode.start_state(mode)
}

///|
fn check_line(
  state : &@mode.ModeState,
  line : String,
  indent : Int32?,
  tokens : Array[(Int32, Int32, String, String?)],
) -> Unit raise {
  assert_eq(state.indent(line.trim_start().to_owned(), line), indent, msg=line)
  let stream = @mode.StringStream::new(line, tab_size=4)
  let actual = []
  if stream.eol() {
    ignore(state.blank_line())
  }
  while !stream.eol() {
    let style = state.token(stream)
    assert_true(
      stream.start < stream.pos && stream.pos <= line.length(),
      msg=line,
    )
    actual.push((stream.start, stream.pos, stream.current(), style))
    stream.start = stream.pos
  }
  assert_eq(actual, tokens, msg=line)
}

///|
test "keywords, identifiers and UTF-16 offsets" {
  let state = go_state()
  check_line(state, "package main", Some(0), [
    (0, 7, "package", Some("keyword")),
    (7, 8, " ", None),
    (8, 12, "main", Some("variable")),
  ])
  check_line(state, "\t变量😀x := len(α)", Some(0), [
    (0, 1, "\t", None),
    (1, 6, "变量😀x", Some("variable")),
    (6, 7, " ", None),
    (7, 8, ":", None),
    (8, 9, "=", Some("operator")),
    (9, 10, " ", None),
    (10, 13, "len", Some("atom")),
    (13, 14, "(", None),
    (14, 15, "α", Some("variable")),
    (15, 16, ")", None),
  ])
  check_line(state, "😀x++ // ok", Some(0), [
    (0, 3, "😀x", Some("variable")),
    (3, 5, "++", Some("operator")),
    (5, 6, " ", None),
    (6, 11, "// ok", Some("comment")),
  ])
}

///|
test "number boundaries" {
  let state = go_state()
  check_line(state, "1e+ .5E-2 0x_FF 07_1 0x .", Some(0), [
    (0, 1, "1", Some("number")),
    (1, 2, "e", Some("variable")),
    (2, 3, "+", Some("operator")),
    (3, 4, " ", None),
    (4, 9, ".5E-2", Some("number")),
    (9, 10, " ", None),
    (10, 15, "0x_FF", Some("number")),
    (15, 16, " ", None),
    (16, 20, "07_1", Some("number")),
    (20, 21, " ", None),
    (21, 22, "0", Some("number")),
    (22, 23, "x", Some("variable")),
    (23, 24, " ", None),
    (24, 25, ".", Some("number")),
  ])
}

///|
test "multiline comments and raw strings" {
  let state = go_state()
  check_line(state, "/* first", Some(0), [(0, 8, "/* first", Some("comment"))])
  check_line(state, "", None, [])
  check_line(state, "end */ x", None, [
    (0, 6, "end */", Some("comment")),
    (6, 7, " ", None),
    (7, 8, "x", Some("variable")),
  ])
  check_line(state, "s := `first", Some(0), [
    (0, 1, "s", Some("variable")),
    (1, 2, " ", None),
    (2, 3, ":", None),
    (3, 4, "=", Some("operator")),
    (4, 5, " ", None),
    (5, 11, "`first", Some("string")),
  ])
  check_line(state, "last` + \"x\\\"y\"", None, [
    (0, 5, "last`", Some("string")),
    (5, 6, " ", None),
    (6, 7, "+", Some("operator")),
    (7, 8, " ", None),
    (8, 14, "\"x\\\"y\"", Some("string")),
  ])
}

///|
test "switch indentation" {
  let state = go_state()
  check_line(state, "switch x {", Some(0), [
    (0, 6, "switch", Some("keyword")),
    (6, 7, " ", None),
    (7, 8, "x", Some("variable")),
    (8, 9, " ", None),
    (9, 10, "{", None),
  ])
  check_line(state, "case 1:", Some(2), [
    (0, 4, "case", Some("keyword")),
    (4, 5, " ", None),
    (5, 6, "1", Some("number")),
    (6, 7, ":", None),
  ])
  check_line(state, "\tcasey()", Some(2), [
    (0, 1, "\t", None),
    (1, 6, "casey", Some("variable")),
    (6, 7, "(", None),
    (7, 8, ")", None),
  ])
  check_line(state, "case 2:", Some(2), [
    (0, 4, "case", Some("keyword")),
    (4, 5, " ", None),
    (5, 6, "2", Some("number")),
    (6, 7, ":", None),
  ])
  check_line(state, "\tdefaultValue()", Some(2), [
    (0, 1, "\t", None),
    (1, 13, "defaultValue", Some("variable")),
    (13, 14, "(", None),
    (14, 15, ")", None),
  ])
  check_line(state, "case 3:", Some(2), [
    (0, 4, "case", Some("keyword")),
    (4, 5, " ", None),
    (5, 6, "3", Some("number")),
    (6, 7, ":", None),
  ])
  check_line(state, "default:", Some(0), [
    (0, 7, "default", Some("keyword")),
    (7, 8, ":", None),
  ])
  check_line(state, "\treturn", Some(2), [
    (0, 1, "\t", None),
    (1, 7, "return", Some("keyword")),
  ])
  check_line(state, "}", Some(0), [(0, 1, "}", None)])
}

///|
test "aligned and closing delimiters" {
  let state = go_state()
  check_line(state, "\tf(变量😀x,", Some(0), [
    (0, 1, "\t", None),
    (1, 2, "f", Some("variable")),
    (2, 3, "(", None),
    (3, 8, "变量😀x", Some("variable")),
    (8, 9, ",", None),
  ])
  check_line(state, "next,", Some(6), [
    (0, 4, "next", Some("variable")),
    (4, 5, ",", None),
  ])
  check_line(state, ")", Some(5), [(0, 1, ")", None)])
  check_line(state, "a[", Some(0), [
    (0, 1, "a", Some("variable")),
    (1, 2, "[", None),
  ])
  check_line(state, "i", Some(2), [(0, 1, "i", Some("variable"))])
  check_line(state, "]", Some(0), [(0, 1, "]", None)])
}
