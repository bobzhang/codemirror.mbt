///|
fn go_state() -> &@mode.ModeState {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=2, tab_size=4),
    @mode.ModeSpec::new("text/x-go"),
  )
  @mode.start_state(mode)
}

///|
test "standalone Go accepts an isolated low surrogate from a JS editor slice" {
  let stream = @mode.StringStream::new("😀")
  stream.pos = 1
  let low = stream.next().unwrap()
  let tokens = @go.State::new().tokenize_line("(" + low)
  assert_eq(tokens.map(t => (t.start, t.end, t.style)), [
    (0, 1, None),
    (1, 2, Some("variable")),
  ])
}

///|
fn check_line(
  state : &@mode.ModeState,
  line : String,
  indent : Int32?,
  tokens : Array[(Int32, Int32, String, String?)],
) -> Unit raise {
  let stream = @mode.StringStream::new(line, tab_size=4)
  ignore(stream.eat_space())
  let text_after = line.clamped_view(start=stream.pos).to_owned()
  assert_eq(state.indent(text_after, line), indent, msg=line)
  stream.pos = 0
  let actual = []
  if stream.eol() {
    ignore(state.blank_line())
  }
  while !stream.eol() {
    let style = state.token(stream)
    assert_true(
      stream.start < stream.pos && stream.pos <= line.length(),
      msg=line,
    )
    actual.push((stream.start, stream.pos, stream.current(), style))
    stream.start = stream.pos
  }
  assert_eq(actual, tokens, msg=line)
}

///|
test "editor indentation consumes a pending switch label as in CodeMirror 5" {
  let state = go_state()
  for line in ["switch x {", "case 1:"] {
    let stream = @mode.StringStream::new(line)
    while !stream.eol() {
      ignore(state.token(stream))
      stream.start = stream.pos
    }
  }
  assert_eq(state.indent("default:", "default:"), Some(0))
  assert_eq(state.indent("default:", "default:"), Some(2))
}
