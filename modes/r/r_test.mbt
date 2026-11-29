///|
fn seq(s : @r.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "numeric rules distinguish leading dots and signed exponents" {
  let s = @r.State::new()
  assert_eq(seq(s, "0xaBc 0XFF 1e2 3e+2L .2e2 .4e-1"), [
    ("0xaBc", Some("number")),
    (" ", None),
    ("0", Some("number")),
    ("XFF", Some("variable")),
    (" ", None),
    ("1", Some("number")),
    ("e2", Some("variable")),
    (" ", None),
    ("3e+2L", Some("number")),
    (" ", None),
    (".2e2", Some("number")),
    (" ", None),
    (".4e-1", Some("number")),
  ])
  assert_eq(seq(s, ".x9")[0], (".x9", Some("keyword")))
  assert_eq(seq(s, "NA_character_")[0].1, Some("atom"))
  assert_eq(seq(s, "return")[0].1, Some("builtin"))
}

///|
test "argument lists, operators and backtick forms keep their boundaries" {
  let s = @r.State::new()
  assert_eq(seq(s, "f(=x)")[2], ("=", Some("arg-is")))
  assert_eq(seq(s, "f(x=y)")[3], ("=", Some("operator")))
  for arrow in ["<-", "<<-", "->", "->>"] {
    assert_eq(seq(s, arrow), [(arrow, Some("operator arrow"))])
  }
  assert_eq(seq(s, "%foo% +$x")[0], ("%foo%", Some("operator variable-2")))
  assert_eq(seq(s, "`name😀`")[0], ("`name😀`", Some("variable-3")))
  assert_eq(seq(s, "``")[0], ("`", Some("variable-3")))
}

///|
test "multiline strings classify escapes without splitting supplementary scalars" {
  let s = @r.State::new()
  assert_eq(seq(s, "\"a\\x6F\\u1234\\U00000041\\123"), [
    ("\"", Some("string")),
    ("a", Some("string")),
    ("\\x6F", Some("string-2")),
    ("\\u1234", Some("string-2")),
    ("\\U00000041", Some("string-2")),
    ("\\123", Some("string-2")),
  ])
  assert_eq(seq(s, "  \\u{abc}𠮷\""), [
    ("  ", None),
    ("\\u{abc}", Some("string-2")),
    ("𠮷\"", Some("string")),
  ])
  assert_eq(@r.tokenize("# note\r\n\r😀\n").map(row => row.length()), [
    1, 0, 1, 0,
  ])
}

///|
test "many braced escapes without a closing brace stay independent" {
  let s = @r.State::new()
  ignore(s.tokenize_line("\""))
  let result = s.tokenize_line("\\u{g".repeat(20000))
  assert_eq(result.length(), 40000)
  assert_eq(result[0], { start: 0, end: 3, style: Some("string-2"), })
  assert_eq(seq(s, "\\u{ok}"), [("\\u{ok}", Some("string-2"))])
}
