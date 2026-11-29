///|
fn tokens(s : @ttcn.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "TTCN standard classes, decorators, preprocessor and macro" {
  let s = @ttcn.State::new()
  assert_eq(tokens(s, "module integer start receive pass"), [
    ("module", Some("keyword")),
    (" ", None),
    ("integer", Some("builtin types")),
    (" ", None),
    ("start", Some("def timerOps")),
    (" ", None),
    ("receive", Some("def portOps")),
    (" ", None),
    ("pass", Some("string verdictConsts")),
  ])
  assert_eq(tokens(s, "%MACRO_9 @tryElse #x"), [
    ("%MACRO_9", Some("atom ttcn3Macros")),
    (" ", None),
    ("@try", Some("keyword")),
    ("Else", Some("variable")),
    (" ", None),
    ("#x", Some("atom preprocessor")),
  ])
}

///|
test "TTCN bit-string suffixes and continued strings and comments" {
  let s = @ttcn.State::new()
  assert_eq(tokens(s, "'101'B 'AF'H \"a\"o"), [
    ("'101'B", Some("string")),
    (" ", None),
    ("'AF'H", Some("string")),
    (" ", None),
    ("\"a\"o", Some("string")),
  ])
  assert_eq(tokens(s, "\"line"), [("\"line", Some("string"))])
  assert_eq(tokens(s, " next\""), [(" ", None), ("next\"", Some("string"))])
  assert_eq(tokens(s, "/* open"), [("/* open", Some("comment"))])
  assert_eq(tokens(s, " close */ 0xff.1"), [
    (" ", None),
    ("close */", Some("comment")),
    (" ", None),
    ("0xff.1", Some("number")),
  ])
}

///|
test "TTCN UTF-16 identifier ranges include both halves and stop before nonbreaking space" {
  assert_eq(tokens(@ttcn.State::new(), "a😀9 x"), [
    ("a😀9", Some("variable")),
    (" ", None),
    ("x", Some("variable")),
  ])
  assert_eq(@ttcn.tokenize("😀\r\n")[0][0].end, 2)
}
