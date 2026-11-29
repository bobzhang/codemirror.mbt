///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, None)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("puppet", (_, _) => {
    @mode.Mode::new("puppet", _ => State::new())
  })
  @mode.define_mime("text/x-puppet", @mode.ModeSpec::new("puppet"))
}

///|
fn init {
  register()
}
