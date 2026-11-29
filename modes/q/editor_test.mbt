///|
test "raw q numeric errors consume one unit, and brackets preserve zero indentation" {
  let m = @q.q_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("q"))
  let state = @mode.start_state(m)
  let line = @mode.StringStream::new("1😀({")
  assert_eq(state.token(line), Some("error"))
  assert_eq(line.pos, 2)
  while !line.eol() {
    line.start = line.pos
    ignore(state.token(line))
  }
  assert_eq(state.indent("}", ""), Some(0))
}
