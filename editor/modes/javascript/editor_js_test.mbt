///|
test "JavaScript wordCharacters sees individual UTF-16 units in the editor" {
  let mode = @javascript.javascript_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("javascript", options={
      "wordCharacters": "[a-z\\uD800-\\uDBFF]",
    }),
  )
  let state = @mode.start_state(mode)
  let line = @mode.StringStream::new("a😀return")
  let tokens = []
  while !line.eol() {
    line.start = line.pos
    let style = state.token(line)
    tokens.push((line.start, line.pos, style))
  }
  assert_eq(tokens[0], (0, 2, Some("variable")))
  assert_eq(tokens[tokens.length() - 1], (3, 9, Some("keyword")))
}
