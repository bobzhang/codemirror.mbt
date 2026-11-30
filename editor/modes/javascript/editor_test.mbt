///|
test "JavaScript extension callbacks preserve a parent's raw token start" {
  let m = @javascript.javascript_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("javascript"),
  )
  let state = @mode.start_state(m)
  let delegated = @mode.StringStream::new("😀return")
  delegated.start = 1
  delegated.pos = 2
  assert_eq(state.token(delegated), Some("variable"))
  assert_eq(delegated.pos, 8)
  let raw = @mode.StringStream::new("😀=>x")
  raw.start = 1
  raw.pos = 1
  assert_eq(state.token(raw), Some("variable"))
  assert_eq(raw.pos, 2)
}

///|
test "a direct negative JavaScript cursor resumes an open comment" {
  let mode = @javascript.javascript_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("javascript"),
  )
  let state = @mode.start_state(mode)
  let open = @mode.StringStream::new("/*")
  assert_eq(state.token(open), Some("comment"))
  let line = @mode.StringStream::new("\t*/x")
  line.start = -2
  line.pos = -2
  assert_eq(state.token(line), Some("comment"))
  assert_eq(line.pos, 3)
}

///|
test "editor scope names preserve the raw UTF-16 token supplied by the parent mode" {
  let state = @mode.start_state(
    @javascript.javascript_mode(
      @mode.ModeConfig::new(),
      @mode.ModeSpec::new("javascript"),
    ),
  )
  let head = @mode.StringStream::new("function f(")
  while !head.eol() {
    head.start = head.pos
    ignore(state.token(head))
  }
  let raw = @mode.StringStream::new("😀word")
  raw.start = 1
  raw.pos = 2
  assert_eq(state.token(raw), Some("def"))
  guard state.get("localVars") is Array([String(name), ..]) else {
    fail("missing parameter")
  }
  assert_eq(name.length(), 5)
  assert_eq(name[0], 0xde00)
}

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
