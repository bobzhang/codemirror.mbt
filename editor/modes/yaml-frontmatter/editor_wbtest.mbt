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

///|
/// Counts its blank lines.
priv struct Blanks {
  count : Ref[Int32]
}

///|
impl @mode.ModeState for Blanks with fn copy(self) {
  self
}

///|
impl @mode.ModeState for Blanks with fn token(_, stream) {
  stream.skip_to_end()
  None
}

///|
impl @mode.ModeState for Blanks with fn blank_line(self) {
  self.count.val += 1
  None
}

///|
test "a blank line reaches the base mode once" {
  let count = Ref::new(0)
  @mode.define_mode("counting-blanks", (_, _) => {
    @mode.Mode::new("counting-blanks", _ => { count, })
  })
  let mode = yaml_frontmatter_mode(
    @mode.ModeConfig::new(),
    @mode.ModeSpec::new("yaml-frontmatter", options={
      "base": Json::string("counting-blanks"),
    }),
  )
  let state = @mode.start_state(mode)
  let stream = @mode.StringStream::new("x")
  while !stream.eol() {
    ignore(state.token(stream))
    stream.start = stream.pos
  }
  assert_eq(state.inner_mode().unwrap().0.name, "counting-blanks")
  ignore(@mode.call_blank_line(mode, state, @mode.StringStream::new("")))
  assert_eq(count.val, 1)
}
