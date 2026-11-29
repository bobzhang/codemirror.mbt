///|
test "JSX preserves a custom editor base and its stream state" {
  let child = @mode.Mode::stateless("portable-jsx-custom-base", stream => {
    stream.skip_to_end()
    Some("custom")
  })
  @mode.define_mode("portable-jsx-custom-base", (_, _) => child)
  let mode = @jsx.jsx_mode(@mode.ModeConfig::new(), {
    name: "jsx",
    options: { "base": "portable-jsx-custom-base" },
  })
  let state = @mode.start_state(mode)
  let line = @mode.StringStream::new("<Component/>")
  assert_eq(state.token(line), Some("custom"))
  assert_eq(line.pos, 12)
  assert_eq(state.inner_mode().unwrap().0.name, "portable-jsx-custom-base")
}

///|
test "JSX retains the raw signed cursor when matching a tag comment" {
  let mode = @jsx.jsx_mode(@mode.ModeConfig::new(), @mode.ModeSpec::new("jsx"))
  let state = @mode.start_state(mode)
  let line = @mode.StringStream::new("<A")
  assert_eq(state.token(line), None)
  assert_eq(state.token(line), Some("tag bracket"))
  line.start = line.pos
  assert_eq(state.token(line), Some("tag"))
  let signed = @mode.StringStream::new("  /*x*/ z")
  signed.pos = -7
  signed.start = -7
  assert_eq(state.token(signed), Some("comment"))
  assert_eq(signed.pos, -2)
}
