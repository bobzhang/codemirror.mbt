///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  @lexer.editor_token(stream, (input, pos) => {
    self.read_token(input.line, input.width, pos)
  })
}

///|
pub fn register() -> Unit {
  @mode.define_mode("cmake", (_, _) => {
    @mode.Mode::new("cmake", _ => State::new())
  })
  @mode.define_mime("text/x-cmake", @mode.ModeSpec::new("cmake"))
}

///|
fn init {
  register()
}
