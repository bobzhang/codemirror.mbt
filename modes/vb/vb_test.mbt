///|
fn word(line : String) -> (String, String?) {
  let t = @vb.State::new().tokenize_line(line)[0]
  (line[t.start:t.end].to_owned(), t.style)
}

///|
test "floating, radix and integer suffix priorities" {
  for
    (line, part, k) in [
      ("12.3fJ", "12.3fJ", "number"),
      ("12.f", "12.", "number"),
      ("12.Fj", "12.Fj", "number"),
      (".3Fj", ".3Fj", "number"),
      ("12FjL", "12FjL", "number"),
      ("&h+10", "&", "operator"),
      ("&h1FeL", "&h1FeL", "number"),
      ("&O78", "&O7", "number"),
      ("0L", "0L", "number"),
      ("#rEgIoN", "#rEgIoN", "keyword"),
      ("isNot", "isNot", "operator"),
      (".Foo", ".Foo", "variable"),
      (".IF", ".IF", "error"),
      ("😀", "😀", "error"),
    ] {
    assert_eq(word(line), (part, Some(k)))
  }
}

///|
test "indent state, do/while and contiguous string errors" {
  let st = @vb.State::new(indent_unit=3)
  ignore(st.tokenize_line("Do While x"))
  assert_eq(st.indent(""), 3)
  assert_eq(st.indent("  Next"), 0)
  ignore(st.tokenize_line("loop"))
  assert_eq(st.indent(""), 0)
  let strings = @vb.State::new(single_line_string_errors=true)
  assert_eq(strings.tokenize_line("\"open")[0].style, Some("error"))
  assert_eq(strings.tokenize_line("end\"")[0].style, Some("string"))
  assert_eq(@vb.tokenize("x\r\n\r").length(), 3)
}

///|
test "rejected leading zeros preserve each callback and the next valid number" {
  let zeros = "0".repeat(16384)
  let line = zeros + "9 000.25 012"
  let spans = @vb.State::new().tokenize_line(line)
  assert_eq(spans.length(), 16390)
  assert_eq(spans[0].style, Some("error"))
  assert_eq(spans[16383].end, 16384)
  assert_eq(spans[16384].style, Some("number"))
  assert_eq(spans[16386].end, 16392)
  assert_eq(spans[16389].style, Some("number"))
}
