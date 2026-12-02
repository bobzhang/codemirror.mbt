///|
fn editor_go_state() -> &@mode.ModeState {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(indent_unit=2, tab_size=4),
    @mode.ModeSpec::new("text/x-go"),
  )
  @mode.start_state(mode)
}

///|
fn check_editor_line(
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
  let state = editor_go_state()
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

///|
test "Go uses the host's token start and its cached hidden-prefix column" {
  let state = editor_go_state()
  let word = @mode.StringStream::new("😀case")
  word.start = 1
  word.pos = 2
  assert_eq(state.token(word), Some("variable"))
  assert_eq(word.pos, 6)
  word.start = -4
  word.pos = 2
  assert_eq(state.token(word), Some("keyword"))

  let state = editor_go_state()
  let stream = @mode.StringStream::new("H\tf(x..", tab_size=4)
  stream.line_start = 2
  stream.start = 6
  assert_eq(stream.column(), 4)
  stream.pos = 2
  stream.start = 2
  assert_eq(state.token(stream), Some("variable"))
  stream.start = stream.pos
  assert_eq(state.token(stream), None)
  stream.start = stream.pos
  assert_eq(state.token(stream), Some("variable"))
  assert_eq(state.indent("next", "next"), Some(5))
}
