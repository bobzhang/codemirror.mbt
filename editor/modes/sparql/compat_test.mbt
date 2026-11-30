///|
test "the standalone and editor packages share the sparql tokenizer" {
  let state : @shared.State = @sparql.State::new()
  let legacy : @sparql.State = state
  assert_eq(legacy.tokenize_line("sample"), @shared.tokenize("sample")[0])
}

///|
#cfg(target="js")
test "the SPARQL editor sees replacements in the same stream" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("sparql"),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("x.x.x")
  assert_eq(state.token(stream), Some("variable"))
  stream.string = "x.x:y"
  stream.start = 2
  stream.pos = 2
  assert_eq(state.token(stream), Some("atom"))
  assert_eq(stream.pos, 5)
}
