///|
test "a parent may keep the token start fixed across thousands of operators" {
  let editor : &@mode.ModeState = EditorState(@shared.State::new())
  let stream = @mode.StringStream::new(":".repeat(16000))
  while !stream.eol() {
    let pos = stream.pos
    ignore(editor.token(stream))
    assert_true(stream.pos > pos)
  }
}

///|
test "a copied state retains exactly the heredoc marker across edits" {
  let editor : &@mode.ModeState = EditorState(@shared.State::new())
  let line = "<<X; " + "a".repeat(1000000)
  assert_eq(editor.token(@mode.StringStream::new(line)), Some("string"))
  let copy = editor.copy()
  for state in [editor, copy] {
    assert_eq(state.token(@mode.StringStream::new("Y")), Some("string"))
    assert_eq(state.token(@mode.StringStream::new("X")), Some("string"))
    assert_eq(state.token(@mode.StringStream::new("42")), Some("number"))
  }
}

///|
test "operator runs keep slice semantics at backed-up editor positions" {
  let state : &@mode.ModeState = EditorState(@shared.State::new())
  let variable = @mode.StringStream::new("${print+")
  variable.start = 2
  assert_eq(state.token(variable), None)
  assert_eq(variable.pos, 7)
  let repeated = @mode.StringStream::new("!".repeat(16000))
  repeated.start = -1
  while !repeated.eol() {
    let pos = repeated.pos
    ignore(state.token(repeated))
    assert_eq(repeated.pos, pos + 1)
  }
  for (text, expected_end) in [("!!!a!!!!:", 1), ("!!!!!!!!:", 9)] {
    let stream = @mode.StringStream::new(text)
    stream.start = -1
    ignore(state.token(stream))
    assert_eq(stream.pos, expected_end)
  }
}
