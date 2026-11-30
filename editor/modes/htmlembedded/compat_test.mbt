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
