///|
test "the editor and standalone paths share qualified RPM formats and states" {
  let format : @shared.Format = @rpm.Format::Changes
  let name = match format {
    @rpm.Format::Changes => "changes"
    @rpm.Format::Spec => "spec"
  }
  assert_eq(name, "changes")
  let editor : @rpm.State = @shared.State::new(format~)
  let portable : @shared.State = editor
  assert_eq(portable.tokenize_line("---")[0].style, Some("tag"))
}
