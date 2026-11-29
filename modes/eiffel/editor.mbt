///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, stream.start, _ => {
    1
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("eiffel", (_, _) => {
    @mode.Mode::new("eiffel", _ => State::new(), line_comment="--")
  })
  @mode.define_mime("text/x-eiffel", @mode.ModeSpec::new("eiffel"))
}

///|
fn init {
  register()
}
