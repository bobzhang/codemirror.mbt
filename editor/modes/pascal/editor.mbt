///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  @lexer.editor_token(stream, (input, pos) => self.read_token(input, pos))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pascal", (_, _) => {
    @mode.Mode::new("pascal", _ => State::new(), electric_chars="{}")
  })
  @mode.define_mime("text/x-pascal", @mode.ModeSpec::new("pascal"))
}

///|
fn init {
  register()
}
