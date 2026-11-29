///|
fn tokens(st : @dylan.State, line : String) -> Array[(String, String?)] {
  st.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "symbol patterns, keyword precedence, radix literals and numeric suffixes" {
  let st = @dylan.State::new()
  for
    (line, first, style) in [
      ("define-x", "define", "def"),
      ("endless", "end", "keyword"),
      ("method", "method", "def"),
      ("signal", "signal", "builtin"),
      ("<a>b>c", "<a>b>", "tag"),
      ("*a*b*c", "*a*b*", "variable-2"),
      ("$amount", "$amount", "variable-3"),
      ("with-cleanup", "with-cleanup", "keyword"),
      ("without-", "without-", "variable"),
      ("<class>:", "<class>:", "atom"),
      ("#REST-more", "#REST", "atom"),
      ("#Xff", "#Xff", "error"),
      ("#o78", "#o7", "number"),
      ("#xFeG", "#xFe", "number"),
      ("-.5S-2+", "-.5S-2", "number"),
      ("1.eX", "1.", "number"),
      (":+2", ":+", "operator"),
    ] {
    assert_eq(tokens(st, line)[0], (first, Some(style)))
  }
}

///|
test "nested comments, quoted symbol continuations and UTF-16 boundaries" {
  let st = @dylan.State::new()
  assert_eq(tokens(st, "/* a /* b */"), [("/* a /* b */", Some("comment"))])
  assert_eq(tokens(st, "  end */ end")[1], ("end */", Some("comment")))
  assert_eq(tokens(st, "#\"a\\"), [("#\"a\\", Some("string"))])
  assert_eq(tokens(st, "  b\" #f")[1], ("b\"", Some("string")))
  assert_eq(st.tokenize_line("😀class").map(t => (t.start, t.end, t.style)), [
    (0, 2, Some("variable-2")),
    (2, 7, Some("def")),
  ])
  assert_eq(@dylan.tokenize("define\r\n\r").length(), 3)
}

///|
test "a long symbol without a colon makes one token per fallback punctuation" {
  let line = "?".repeat(16384)
  let spans = @dylan.State::new().tokenize_line(line)
  assert_eq(spans.length(), line.length())
  assert_eq(spans[0].style, Some("variable-2"))
  assert_eq(spans.last().unwrap().end, line.length())
}
