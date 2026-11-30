///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, _ => 1)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("apl", (_, _) => @mode.Mode::new("apl", _ => State::new()))
  @mode.define_mime("text/apl", @mode.ModeSpec::new("apl"))
}

///|
fn init {
  register()
}
