///|
test "delegated Pig lookup uses the parent token start and raw position" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("text/x-pig"),
  )
  let state = @mode.start_state(m)
  let s = @mode.StringStream::new("LOAD")
  s.pos = 3
  assert_eq(state.token(s), Some("keyword"))
  assert_eq(s.pos, 4)
  let emoji = @mode.StringStream::new("😀LOAD")
  emoji.start = 1
  emoji.pos = 2
  assert_eq(state.token(emoji), Some("variable"))
}

///|
test "parent rewinds preserve empty dictionary keys and editor uses Unicode 18" {
  let m = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("pig", options={
      "keywords": { "": true, "꟝": true },
      "builtins": { "": true },
    }),
  )
  let state = @mode.start_state(m)
  let stream = @mode.StringStream::new("x)Z")
  stream.start = 2
  assert_eq(state.token(stream), Some("variable-2"))
  assert_eq(stream.pos, 2)
  assert_eq(state.token(@mode.StringStream::new("ɷ")), Some("keyword"))
}
