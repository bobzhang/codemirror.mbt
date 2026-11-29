///|
test "TiddlyWiki honors an embedded line start and raw block callback" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("tiddlywiki"),
  )
  let s = @mode.start_state(mode)
  let st = @mode.StringStream::new("ab{{{")
  st.pos = 2
  st.start = 2
  st.line_start = 2
  assert_eq(s.token(st), Some("comment"))
  assert_eq(st.pos, 5)
  let branch = s.copy()
  assert_eq(branch.token(@mode.StringStream::new("}}}")), Some("comment"))
  assert_eq(branch.token(@mode.StringStream::new("!title")), Some("header"))
  let input = @mode.StringStream::new("ax")
  input.pos = 1
  assert_eq(s.token(input), Some("comment"))
  assert_eq(input.pos, 1)
}

///|
test "TiddlyWiki macro recognition uses the parent token start" {
  let mode = @mode.get_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("tiddlywiki"),
  )
  let s = @mode.start_state(mode)
  let stream = @mode.StringStream::new("<<list>>")
  assert_eq(s.token(stream), Some("macro"))
  assert_eq(s.token(stream), Some("macro"))
  assert_eq(stream.pos, 2)
  stream.start = 2
  assert_eq(s.token(stream), Some("keyword"))
  assert_eq(stream.pos, 6)
}
