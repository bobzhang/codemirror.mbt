///|
fn tokens(s : @livescript.State, line : String) -> Array[(String, String?)] {
  s.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "reserved words, labels, key state and radix/literal boundaries" {
  let st = @livescript.State::new()
  for
    (line, first, k) in [
      ("import all x", "import all", "keyword"),
      ("for ownx", "for", "keyword"),
      ("typeof!x", "typeof", "keyword"),
      ("if-x", "if-x", "variable"),
      ("if :x", "if :", "identifier"),
      ("if ::", "if", "keyword"),
      ("ifλ", "if", "keyword"),
      ("implements", "implements", "keyword"),
      ("interface", "interface", "invalid illegal"),
      ("RegExp", "RegExp", "language support class"),
      ("decodeURIComponent", "decodeURIComponent", "language support function"),
      ("36rZ_q", "36rZ_q", "constant numeric"),
      ("0x1G", "0x1", "constant numeric"),
      ("12.3e-2x", "12.3e-2x", "constant numeric"),
      ("...x", "...", "keyword operator"),
    ] {
    assert_eq(tokens(@livescript.State::new(), line)[0], (first, Some(k)))
  }
  let prop = tokens(st, "foo. true")
  assert_eq(prop.last().unwrap(), ("true", Some("identifier")))
  assert_eq(st.tokenize_line("😀x")[0].end, 3)
}

///|
test "regex classes, quoted strings, heregex whitespace and line terminators" {
  let st = @livescript.State::new()
  assert_eq(
    tokens(st, "/[a/b]\\//gi")[0],
    ("/[a/b]\\//gi", Some("string regex")),
  )
  assert_eq(tokens(st, " // open")[1], ("//", Some("string regex")))
  assert_eq(
    tokens(st, "  # comment")[0],
    ("  # comment", Some("comment regex")),
  )
  assert_eq(tokens(st, " end //g?")[0], (" end //g?", Some("string regex")))
  assert_eq(tokens(st, "/*x")[1], ("x", Some("comment doc")))
  assert_eq(tokens(st, "y*/z")[0], ("y*/", Some("comment doc")))
  assert_eq(tokens(st, "#x\u2028yes")[0], ("#x", Some("comment")))
  assert_eq(@livescript.tokenize("x\r\n\r").length(), 3)
}

///|
test "many short heregex tokens on a line without a closing delimiter" {
  let st = @livescript.State::new()
  ignore(st.tokenize_line("//"))
  assert_eq(st.tokenize_line("word ".repeat(4096)).length(), 8192)
  assert_eq(tokens(st, "done //")[0], ("done //", Some("string regex")))
}

///|
test "unclosed regexp classes fall back at each whitespace boundary" {
  let line = "/[ ".repeat(4096)
  let spans = @livescript.State::new().tokenize_line(line)
  assert_eq(spans.length(), 8192)
  assert_eq(spans[0].style, Some("keyword operator"))
  assert_eq(spans.last().unwrap().end, line.length())
}

///|
test "regexps with closed classes and no slash, and terminators in literals" {
  let st = @livescript.State::new()
  let no_slash = "/[ ".repeat(4096) + "]"
  assert_eq(st.tokenize_line(no_slash).length(), 8193)
  let chunks = "x\u2028".repeat(2048)
  let doc = @livescript.State::new().tokenize_line("/*" + chunks + "*/if")
  assert_eq(doc.last().unwrap().style, Some("keyword"))
  let quoted = @livescript.State::new().tokenize_line("'" + chunks)
  assert_eq(quoted.length(), 4097)
  assert_eq(quoted.last().unwrap().style, Some("error"))
  assert_eq(
    @livescript.State::new().tokenize_line("'" + chunks + "'").length(),
    2,
  )
}

///|
test "many classes in one regexp and failed escapes inside an unfinished quote" {
  let re = "/a" + "[a]".repeat(2048) + "/g"
  let regexps = @livescript.State::new().tokenize_line(re)
  assert_eq(regexps.length(), 1)
  assert_eq(regexps[0].end, re.length())
  let line = "'" + "\\\u2028".repeat(1024)
  let tokens = @livescript.State::new().tokenize_line(line)
  assert_eq(tokens.length(), 2049)
  assert_eq(tokens.last().unwrap().style, Some("error"))
}

///|
test "failed regexp escapes and slash-rich comments after division" {
  let comment = "# [" + "x/".repeat(16384)
  let st = @livescript.State::new()
  let tokens = st.tokenize_line("x / y " + comment)
  assert_eq(tokens.last().unwrap().style, Some("comment"))
  let bad = "/[\\\u2028 ".repeat(1024)
  assert_eq(st.tokenize_line(bad).last().unwrap().end, bad.length())
}

///|
test "overlapping classes reuse visited ranges before a slash-heavy comment" {
  let st = @livescript.State::new()
  let line = "/[ /[ # " + "x/".repeat(100000)
  let spans = st.tokenize_line(line)
  assert_eq(spans.length(), 5)
  assert_eq(spans.last().unwrap().style, Some("comment"))
  assert_eq(st.tokenize_line("/[\\a ".repeat(4096)).length(), 8192)
}

///|
test "overlapping closed character classes share the failed regexp continuation" {
  let line = "/[ ".repeat(4096) + "]" + "x".repeat(8192)
  let parts = @livescript.State::new().tokenize_line(line)
  assert_eq(parts[0].style, Some("keyword operator"))
  assert_eq(parts[parts.length() - 1].end, line.length())
}

///|
test "division signs in short array elements share failed regexp suffixes" {
  let line = "[" + "[x / y], ".repeat(4096) + "]"
  let tokens = @livescript.State::new().tokenize_line(line)
  assert_eq(tokens[0].style, Some("lparen"))
  assert_eq(tokens[tokens.length() - 1].end, line.length())
}
