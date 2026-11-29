///|
fn go_state() -> @go.State {
  @go.State::new()
}

///|
fn check_line(
  state : @go.State,
  line : String,
  indent : Int32?,
  tokens : Array[(Int32, Int32, String, String?)],
) -> Unit raise {
  assert_eq(state.indent(line.trim_start().to_owned()), indent, msg=line)
  let actual = state
    .tokenize_line(line, tab_size=4)
    .map(t => (t.start, t.end, t.text, t.style))
  assert_eq(actual, tokens, msg=line)
}
