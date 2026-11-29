///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, stream.start)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("velocity", (_, _) => {
    @mode.Mode::new(
      "velocity",
      _ => State::new(),
      block_comment_start="#*",
      block_comment_end="*#",
      line_comment="##",
      props={ "fold": Json::string("velocity") },
    )
  })
  @mode.define_mime("text/velocity", @mode.ModeSpec::new("velocity"))
}

///|
fn init {
  register()
}
