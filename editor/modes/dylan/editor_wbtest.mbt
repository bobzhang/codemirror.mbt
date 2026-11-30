///|
test "raw Dylan cursors honor current text and signed regex slice offsets" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("dylan"))
  for
    (line, pos, start, end, style) in [
      ("xclass", 3, 1, 6, "def"),
      ("x<tag>", -5, 0, 0, "tag"),
      ("😀end", 1, 1, 2, "variable-2"),
      ("class", 8, 0, 8, "def"),
      (":+2", 0, 0, 2, "operator"),
    ] {
    let st = (m.start_state)(0)
    let stream = @mode.StringStream::new(line)
    stream.pos = pos
    stream.start = start
    assert_eq(st.token(stream), Some(style))
    assert_eq(stream.pos, end)
  }
}

///|
test "an embedded caller can change the visible line before the next symbol" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("dylan"))
  let state = (m.start_state)(0)
  let stream = @mode.StringStream::new("?????")
  assert_eq(state.token(stream), Some("variable-2"))
  assert_eq(stream.pos, 1)
  stream.string = "?abc:"
  stream.start = stream.pos
  assert_eq(state.token(stream), Some("atom"))
  assert_eq(stream.pos, 5)
}

///|
test "finishing a symbol releases its line from the saved editor state" {
  let state = State::new()
  let editor : &@mode.ModeState = Editor::{ state, }
  let line = "word".repeat(4096)
  let stream = @mode.StringStream::new(line)
  assert_eq(editor.token(stream), Some("variable"))
  stream.string = "????"
  stream.pos = 0
  stream.start = 0
  ignore(editor.token(stream))
  stream.string = " "
  stream.pos = 0
  ignore(editor.token(stream))
}

///|
test "a symbol run shorter than the rest of the visible editor line" {
  let state : &@mode.ModeState = Editor::{ state: State::new(), }
  let line = "?".repeat(4800) + " ".repeat(4801)
  let s = @mode.StringStream::new(line)
  for i in 0..<4800 {
    s.start = s.pos
    assert_eq(state.token(s), Some("variable-2"))
    assert_eq(s.pos, i + 1)
  }
  s.start = s.pos
  assert_eq(state.token(s), None)
  assert_eq(s.pos, line.length())
}

///|
test "partial editor queries own independent lookahead per input stream" {
  let state : &@mode.ModeState = Editor::{ state: State::new(), }
  let first = @mode.StringStream::new("?a " + "long".repeat(1024))
  let second = @mode.StringStream::new("?b:")
  let reader = symbols_for_stream(first)
  assert_true(physical_equal(reader, symbols_for_stream(first)))
  assert_false(physical_equal(reader, symbols_for_stream(second)))
  assert_eq(state.token(first), Some("variable-2"))
  assert_eq(first.pos, 1)
  assert_eq(state.token(second), Some("atom"))
}

///|
test "a reused stream releases its old source after partial token queries" {
  let state : &@mode.ModeState = Editor::{ state: State::new(), }
  let long = "??? " + "a".repeat(1000000)
  let stream = @mode.StringStream::new(long)
  ignore(state.token(stream))
  stream.string = "1"
  stream.pos = 0
  stream.start = 0
  assert_eq(state.token(stream), Some("number"))
  stream.string = long
  stream.pos = 0
  ignore(state.token(stream))
  stream.string = "???"
  stream.start = stream.pos
  ignore(state.token(stream))
}

///|
test "early keywords preserve the remaining validated symbol interval" {
  let editor : &@mode.ModeState = Editor::{ state: State::new(), }
  let stream = @mode.StringStream::new("?end".repeat(4096))
  for _ in 0..<4096 {
    stream.start = stream.pos
    assert_eq(editor.token(stream), Some("variable-2"))
    stream.start = stream.pos
    assert_eq(editor.token(stream), Some("keyword"))
  }
}

///|
test "a succession of early keywords can bypass symbol lookahead" {
  let editor : &@mode.ModeState = Editor::{ state: State::new(), }
  let stream = @mode.StringStream::new("?" + "end".repeat(8000))
  assert_eq(editor.token(stream), Some("variable-2"))
  for _ in 0..<8000 {
    stream.start = stream.pos
    assert_eq(editor.token(stream), Some("keyword"))
  }
  assert_eq(stream.pos, stream.string.length())
}
