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
  @mode.define_mode("fortran", (_, _) => {
    @mode.Mode::new("fortran", _ => State::new())
  })
  @mode.define_mime("text/x-fortran", @mode.ModeSpec::new("fortran"))
}

///|
fn init {
  register()
}
