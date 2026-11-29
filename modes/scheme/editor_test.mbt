///|
test "raw Scheme callbacks preserve a zero-width datum comment and a rewound continuation" {
  let m = @mode.get_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("scheme"))
  let state = @mode.start_state(m)
  let line = @mode.StringStream::new("#;)")
  assert_eq(state.token(line), Some("comment"))
  line.start = line.pos
  assert_eq(state.token(line), Some("comment"))
  assert_eq(line.pos, 2)
  assert_eq(state.token(line), Some("bracket"))
  assert_eq(line.pos, 3)
  let open = @mode.StringStream::new("\"")
  assert_eq(state.token(open), Some("string"))
  let more = @mode.StringStream::new("x\"y")
  more.start = -1
  more.pos = -1
  assert_eq(state.token(more), Some("string"))
  assert_eq(more.pos, 2)
}
