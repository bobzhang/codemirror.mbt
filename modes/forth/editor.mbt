///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, words: self.words.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("forth", (_, _) => {
    @mode.Mode::new("forth", _ => State::new())
  })
  @mode.define_mime("text/x-forth", @mode.ModeSpec::new("forth"))
}

///|
fn init {
  register()
}
