///|
test "PEG brace counting uses the token start returned by its JavaScript child" {
  let child = @mode.Mode::stateless("peg-test-child", stream => {
    if stream.eat("{") is Some(_) {
      stream.start = stream.pos
      ignore(stream.eat_space())
      return None
    }
    stream.skip_to_end()
    Some("child")
  })
  let editor : Editor = {
    grammar: @shared.Grammar::new(),
    js_mode: child,
    local_state: None,
  }
  let state : &@mode.ModeState = editor
  let stream = @mode.StringStream::new("{ rule")
  assert_eq(state.token(stream), None)
  assert_eq(stream.current(), " ")
  assert_eq(stream.pos, 2)
  stream.start = stream.pos
  assert_eq(state.token(stream), Some("variable-2"))
  assert_eq(stream.current(), "rule")
}
