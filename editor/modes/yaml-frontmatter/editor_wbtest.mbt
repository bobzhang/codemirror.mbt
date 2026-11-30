///|
test "an embedded signed opening-marker cursor uses the upstream substring length" {
  let state = @mode.start_state(
    yaml_frontmatter_mode(
      @mode.ModeConfig::new(),
      @mode.ModeSpec::new("yaml-frontmatter"),
    ),
  )
  let stream = @mode.StringStream::new("x---")
  stream.start = -3
  stream.pos = -3
  ignore(state.token(stream))
  assert_eq(state.inner_mode().unwrap().0.name, "yaml")
}
