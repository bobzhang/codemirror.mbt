///|
fn tokens(st : @elm.State, line : String) -> Array[(String, String?)] {
  st.tokenize_line(line).map(t => (line[t.start:t.end].to_owned(), t.style))
}

///|
test "Elm declarations, reserved words, numeric prefixes, operators and whitespace" {
  let st = @elm.State::new()
  assert_eq(tokens(st, "add2 x")[0], ("add2", Some("def")))
  assert_eq(tokens(st, " add2")[1], ("add2", Some("variable")))
  assert_eq(tokens(st, "Type_X")[0], ("Type_X", Some("variable-2")))
  assert_eq(tokens(st, "exposing")[0], ("exposing", Some("keyword")))
  assert_eq(tokens(st, "012e-"), [
    ("0", Some("number")),
    ("12e-", Some("number")),
  ])
  assert_eq(tokens(st, "0Xq")[0], ("0X", Some("number")))
  assert_eq(tokens(st, "|--")[0], ("|--", Some("keyword")))
  assert_eq(tokens(st, "-- tail")[0], ("-- tail", Some("comment")))
  assert_eq(tokens(st, "\t")[0], ("\t", Some("error")))
  assert_eq(st.tokenize_line("😀x")[0].end, 2)
}

///|
test "the Elm matcher searches escaped quotes throughout the line" {
  let st = @elm.State::new()
  let text = "\"x\" z \\\" q \" tail"
  assert_eq(tokens(st, text)[0], ("\"x\" z \\\" q \"", Some("string")))
  assert_eq(tokens(st, "'oops")[0], ("'oops", Some("error")))
  let line = "'x' ".repeat(2048)
  assert_eq(st.tokenize_line(line).length(), 4096)
}

///|
test "nested comments, triple quotes and embedded GLSL continue across lines" {
  let st = @elm.State::new()
  assert_eq(tokens(st, "{- x {- inner")[0].1, Some("comment"))
  assert_eq(tokens(st, "-} y -} as")[0], ("-} y -}", Some("comment")))
  assert_eq(tokens(st, "\"\"\"")[0].1, Some("string"))
  assert_eq(tokens(st, "😀\"\"\" of")[0], ("😀\"\"\"", Some("string")))
  assert_eq(tokens(st, "[glsl| vec4")[0].1, Some("string"))
  assert_eq(tokens(st, "λ|] end")[0], ("λ|]", Some("string")))
  assert_eq(@elm.tokenize("\r\nmodule\r").length(), 3)
}

///|
test "the editor copy shares the current nested-comment depth" {
  let original = @elm.State::new()
  ignore(original.tokenize_line("{-"))
  let copy = original.copy_for_editor()
  ignore(copy.tokenize_line("-}"))
  assert_eq(tokens(original, "-}x"), [("-}x", Some("comment"))])
}
