///|
test "pending definition groups and nested interpolation stacks are independently copied" {
  let state = @mode.start_state(
    @mode.get_mode(
      @mode.ModeConfig::new(),
      @mode.ModeSpec::new("text/x-moonbit"),
    ),
  )
  let input = @mode.StringStream::new("fn[T] Box::name() {")
  assert_eq(state.token(input), Some("keyword"))
  let copy = state.copy()
  let rest = @mode.StringStream::new("[T] Box::name")
  for expected in [None, None, Some("variable-3"), Some("def")] {
    input.start = input.pos
    rest.start = rest.pos
    assert_eq(copy.token(rest), expected)
    assert_eq(state.token(input), expected)
    assert_eq(input.current(), rest.current())
  }
  let str = @mode.StringStream::new("\"a\\{ {")
  while !str.eol() {
    str.start = str.pos
    ignore(state.token(str))
  }
  assert_eq(state.get("state"), Json::string("brace"))
  assert_eq(state.get("stack"), ["start", "string", "interp"])
  assert_eq(copy.get("state"), Json::string("start"))
}

///|
test "an unterminated string pops in a zero-width callback at virtual SOL" {
  let st = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("moonbit")),
  )
  ignore(st.token(@mode.StringStream::new("\"")))
  let line = @mode.StringStream::new("xxlet")
  line.pos = 2
  line.start = 2
  line.line_start = 2
  assert_eq(st.token(line), None)
  assert_eq(line.pos, 2)
  assert_eq(st.token(line), Some("keyword"))
}

///|
test "a negative position on an empty stream still advances" {
  let s = @mode.start_state(
    @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("moonbit")),
  )
  let line = @mode.StringStream::new("")
  line.pos = -1
  assert_eq(s.token(line), None)
  assert_eq(line.pos, 0)
}
