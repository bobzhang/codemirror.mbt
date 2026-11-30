///|
test "Ruby EOL callback backs up an overshooting Haml parent cursor" {
  let state = @mode.start_state(
    @haml.haml_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("haml")),
  )
  let first = @mode.StringStream::new("=x,")
  while !first.eol() {
    first.start = first.pos
    ignore(state.token(first))
  }
  let cursor = @mode.StringStream::new("x")
  cursor.start = 2
  cursor.pos = 2
  ignore(state.token(cursor))
  assert_eq(cursor.pos, 1)
}
