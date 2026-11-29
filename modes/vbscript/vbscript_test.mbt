///|
fn first(line : String, is_asp~ : Bool = false) -> (String, String?) {
  let x = @vbscript.State::new(is_asp~).tokenize_line(line)[0]
  (line[x.start:x.end].to_owned(), x.style)
}

///|
test "word boundaries, number guards, builtin objects and member precedence" {
  for
    (line, word, k) in [
      ("On Error Resume Next foo", "On Error Resume Next", "keyword"),
      ("on error goto 0_", "on", "variable"),
      ("option explicit!", "option explicit", "keyword"),
      ("Rem x", "Rem x", "comment"),
      ("Rem_foo", "Rem_foo", "variable"),
      ("&H1A", "&", "operator"),
      ("&H10", "&H10", "number"),
      ("1.5J", "1", "error"),
      ("Execute", "Execute", "variable-2"),
      ("vbCrLf", "vbCrLf", "variable-2"),
      (".end", ".end", "variable-2"),
      (".End", ".End", "variable"),
      ("Len", "Len", "builtin"),
      (".Len", ".Len", "variable"),
      ("😀", "😀", "error"),
      (".3", ".3", "number"),
    ] {
    assert_eq(first(line), (word, Some(k)))
  }
  assert_eq(first("Response").1, Some("variable"))
  assert_eq(first("Response", is_asp=true).1, Some("variable-2"))
  assert_eq(first("mapPath", is_asp=true).1, Some("variable-2"))
}

///|
test "indent suppression, continuation, and empty lines" {
  let s = @vbscript.State::new(indent_unit=3, single_line_string_errors=true)
  ignore(s.tokenize_line("Do While foo"))
  assert_eq(s.indent(""), 3)
  ignore(s.tokenize_line("Exit Do"))
  assert_eq(s.indent("next"), 3)
  assert_eq(s.tokenize_line("\"s")[0].style, Some("error"))
  assert_eq(s.tokenize_line("end\"")[0].style, Some("string"))
  assert_eq(@vbscript.tokenize("a\r\n\n").length(), 3)
}

///|
test "dotted identifier lookahead stays within one physical line" {
  let input = "12.".repeat(8192) + "word"
  let st = @vbscript.State::new()
  let spans = st.tokenize_line(input)
  assert_eq(spans[0].style, Some("error"))
  assert_eq(spans[spans.length() - 1].style, Some("variable"))
  assert_eq(spans[spans.length() - 1].end, input.length())
  assert_eq(st.tokenize_line("12.5")[0].style, Some("number"))
}
