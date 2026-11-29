///|
test "a parent may keep the token start fixed across thousands of operators" {
  let editor : &@mode.ModeState = State::new()
  let stream = @mode.StringStream::new(":".repeat(16000))
  while !stream.eol() {
    let pos = stream.pos
    ignore(editor.token(stream))
    assert_true(stream.pos > pos)
  }
}

///|
test "a copied state retains exactly the heredoc marker across edits" {
  let editor : &@mode.ModeState = State::new()
  let line = "<<X; " + "a".repeat(1000000)
  assert_eq(editor.token(@mode.StringStream::new(line)), Some("string"))
  let copy = editor.copy()
  for state in [editor, copy] {
    assert_eq(state.token(@mode.StringStream::new("Y")), Some("string"))
    assert_eq(state.token(@mode.StringStream::new("X")), Some("string"))
    assert_eq(state.token(@mode.StringStream::new("42")), Some("number"))
  }
}
