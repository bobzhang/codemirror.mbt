///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, stream.sol(), _ => {
    1
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("gherkin", (_, _) => {
    @mode.Mode::new("gherkin", _ => State::new())
  })
  @mode.define_mime("text/x-feature", @mode.ModeSpec::new("gherkin"))
}

///|
fn init {
  register()
}
