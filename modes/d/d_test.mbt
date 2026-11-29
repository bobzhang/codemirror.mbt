///|
fn tokens(st : @d.State, line : String) -> Array[(String, String?)] {
  st.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "D operators, metadata, keywords and numeric boundaries" {
  let st = @d.State::new()
  for
    (line, first, style) in [
      ("uint a", "uint", "builtin"),
      ("short x", "short", "keyword"),
      ("foreach_reverse(", "foreach_reverse", "keyword"),
      ("true!", "true", "atom"),
      ("@safe$x+", "@safe$x", "meta"),
      ("123.xyz_1+4", "123.xyz_1", "number"),
      ("~name", "~name", "variable"),
      ("&&|/*", "&&|/*", "operator"),
    ] {
    assert_eq(tokens(st, line)[0], (first, Some(style)))
  }
  assert_eq(st.tokenize_line("x😀名 = 1")[0].end, 4)
}

///|
test "block comment forms and escaped multiline quotes preserve continuation" {
  let st = @d.State::new()
  assert_eq(
    tokens(st, "/+ outer /+ inner +/ x")[0],
    ("/+ outer /+ inner +/", Some("comment")),
  )
  assert_eq(tokens(st, "/* open")[0].1, Some("comment"))
  assert_eq(tokens(st, "   done */ int")[1], ("done */", Some("comment")))
  assert_eq(tokens(st, "\"one\\")[0].1, Some("string"))
  assert_eq(tokens(st, "  two\";")[1], ("two\"", Some("string")))
  assert_eq(tokens(st, "`unclosed")[0].1, Some("string"))
  assert_eq(tokens(st, "return")[0].1, Some("keyword"))
  assert_eq(@d.tokenize("\r\nint x;\r").length(), 3)
}
