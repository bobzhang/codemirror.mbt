///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  @lexer.editor_token(stream, (input, pos) => {
    self.state.read_code_unit(input, pos)
  })
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pascal", (_, _) => {
    @mode.Mode::new(
      "pascal",
      _ => Editor::{ state: State::new(), },
      electric_chars="{}",
    )
  })
  @mode.define_mime("text/x-pascal", @mode.ModeSpec::new("pascal"))
}

///|
fn init {
  register()
}
