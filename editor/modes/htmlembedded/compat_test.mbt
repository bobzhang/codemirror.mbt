///|
test "the editor and standalone paths share qualified embedded scripts and states" {
  let script : @shared.Script = @htmlembedded.Script::Ruby
  let name = match script {
    @htmlembedded.Script::Ruby => "ruby"
    _ => "other"
  }
  assert_eq(name, "ruby")
  let editor : @htmlembedded.State = @shared.State::new(script~)
  let portable : @shared.State = editor
  let source = "<%= nil %>"
  assert_eq(
    portable.tokenize_line(source),
    @htmlembedded.tokenize(source, script~)[0],
  )
}

///|
#cfg(target="js")
test "importing HTMLEmbedded registers its HTML and script modes" {
  for
    (mime, script) in [
      ("application/x-ejs", "javascript"),
      ("application/x-erb", "ruby"),
      ("application/x-jsp", "clike"),
      ("application/x-aspx", "clike"),
    ] {
    let mode = @mode.get_mode(
      @mode.ModeConfig::new(),
      @mode.ModeSpec::new(mime),
    )
    let state = @mode.start_state(mode)
    assert_eq(state.inner_mode().unwrap().0.name, "htmlmixed")
    let stream = @mode.StringStream::new("<%42%>")
    ignore(state.token(stream))
    assert_eq(state.inner_mode().unwrap().0.name, script)
    stream.start = stream.pos
    assert_eq(state.token(stream), Some("number"))
  }
}
