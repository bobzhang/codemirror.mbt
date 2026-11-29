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
  @mode.define_mode("spreadsheet", (_, _) => {
    @mode.Mode::new("spreadsheet", _ => State::new())
  })
  @mode.define_mime("text/x-spreadsheet", @mode.ModeSpec::new("spreadsheet"))
}

///|
fn init {
  register()
}
