///|
fn tokens(line : String) -> Array[(Int32, Int32, String?)] {
  @lua.State::new().tokenize_line(line).map(s => (s.start, s.end, s.style))
}

///|
test "keywords, builtin patterns, numbers and Unicode offsets" {
  assert_eq(tokens("IF ioXopen 1e%foo 😀𠮷"), [
    (0, 2, Some("keyword")),
    (2, 3, None),
    (3, 10, Some("builtin")),
    (10, 11, None),
    (11, 17, Some("number")),
    (17, 18, None),
    (18, 20, None),
    (20, 22, None),
  ])
  for
    word in [
      "_G", "require", "math.abs", "io-open", "table0concat", "os\\clock",
    ] {
    assert_eq(tokens(word), [(0, word.length(), Some("builtin"))])
  }
  assert_eq(tokens("table.foo"), [(0, 9, Some("variable"))])
}

///|
test "custom names use the source spelling and give standard names priority" {
  let s = @lua.State::new(is_special=word => {
    word.has_prefix("M") || word == "local"
  })
  assert_eq(s.tokenize_line("My_Name")[0].style, Some("variable-2"))
  assert_eq(s.tokenize_line("my_name")[0].style, Some("variable"))
  assert_eq(s.tokenize_line("local")[0].style, Some("keyword"))
  assert_eq(s.tokenize_line("Math.Pi")[0].style, Some("builtin"))
}

///|
test "long brackets close at exactly their opening level" {
  let parts = @lua.tokenize("x=[==[ hi\r\n\n   ]=]\r]==]😀")
  assert_eq(parts[0][2].style, Some("string"))
  assert_eq(parts[1], [])
  assert_eq(parts[2], [
    { start: 0, end: 3, style: None, },
    { start: 3, end: 6, style: Some("string"), },
  ])
  assert_eq(parts[3], [
    { start: 0, end: 4, style: Some("string"), },
    { start: 4, end: 6, style: None, },
  ])
  let comments = @lua.tokenize(
    "--[[=[ body\n]=] return\n--[=[single line\nlocal",
  )
  assert_eq(comments[1][0].style, Some("comment"))
  assert_eq(comments[1][2].style, Some("keyword"))
  assert_eq(comments[3][0].style, Some("keyword"))
}

///|
test "quotes continue only after an unescaped trailing backslash" {
  let src = "\u{FEFF}'a\\\n  b' print\n\"c\\\\\nreturn"
  let parts = @lua.tokenize(src)
  assert_eq(parts[0][0].style, None)
  assert_eq(parts[0][1].style, Some("string"))
  assert_eq(parts[1][0].style, None)
  assert_eq(parts[1][1].style, Some("string"))
  assert_eq(parts[1][3].style, Some("builtin"))
  assert_eq(parts[3][0].style, Some("keyword"))
}

///|
test "indentation uses base column, case-insensitive delimiters and prefix dedent" {
  let s = @lua.State::new(indent_unit=3, base=4)
  ignore(s.tokenize_line("function f() IF x then"))
  assert_eq(s.indent("return"), 10)
  assert_eq(s.indent("ENDing"), 7)
  assert_eq(s.indent("ELSEIF"), 7)
  assert_eq(s.indent(" else"), 10)
  ignore(s.tokenize_line("-- end }"))
  assert_eq(s.indent("x"), 10)
  ignore(s.tokenize_line("end end"))
  assert_eq(s.indent("x"), 4)
}

///|
test "a host token starting inside a surrogate pair supplies valid callback text" {
  let state = @lua.State::new(is_special=word => {
    @utf8.encode(word) == @utf8.encode("�abc")
  })
  assert_eq(state.read_raw("😀abc", 1, 2), (5, Some("variable-2")))
}
