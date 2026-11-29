///|
test "character classes retain their state after consuming a negatively offset stream" {
  let s = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("ebnf")),
  )
  assert_eq(s.token(@mode.StringStream::new("[")), Some("bracket"))
  let stream = @mode.StringStream::new("ab")
  stream.pos = -1
  assert_eq(s.token(stream), Some("operator"))
  assert_eq(stream.pos, 2)
  let next = @mode.StringStream::new("c]")
  assert_eq(s.token(next), Some("operator"))
  assert_eq(next.pos, 1)
}

///|
test "the editor resolves its embedded JavaScript from MoonBit mode options" {
  let config = @mode.ModeConfig::new(extra={
    "bracesMode": Json::string("javascript"),
  })
  let state = @mode.start_state(
    @mode.get_mode(config, @mode.ModeSpec::new("ebnf")),
  )
  let line = @mode.StringStream::new("{ const x = 3; }")
  let got : Array[(String, String?)] = []
  while !line.eol() {
    line.start = line.pos
    let style = state.token(line)
    got.push((line.current(), style))
  }
  assert_true(got.contains(("{", Some("matchingbracket"))))
  assert_true(got.contains(("const", Some("keyword"))))
  assert_true(got.contains(("x", Some("def"))))
  assert_true(got.contains(("}", Some("matchingbracket"))))
}
