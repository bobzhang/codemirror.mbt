///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, stream.start, None)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("elm", (_, _) => {
    @mode.Mode::new("elm", _ => State::new(), line_comment="--")
  })
  @mode.define_mime("text/x-elm", @mode.ModeSpec::new("elm"))
}

///|
fn init {
  register()
}
