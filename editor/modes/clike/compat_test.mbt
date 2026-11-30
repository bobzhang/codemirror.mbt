///|
test "the editor and standalone paths share qualified C-like dialects and states" {
  let dialect : @shared.Dialect = @clike.Dialect::Cpp
  let name = match dialect {
    @clike.Dialect::Cpp => "C++"
    _ => "other"
  }
  assert_eq(name, "C++")
  let editor : @clike.State = @shared.State::new(dialect~)
  let portable : @shared.State = editor
  assert_eq(portable.tokenize_line("int x;")[0].style, Some("type"))
}
