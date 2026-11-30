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
  @mode.define_mode("gas", (_, spec) => {
    let initial = State::new(
      architecture=spec.get_string("architecture").unwrap_or("x86"),
    )
    @mode.Mode::new(
      "gas",
      _ => Editor::{ state: initial.copy(), },
      line_comment=initial.line_comment(),
      block_comment_start="/*",
      block_comment_end="*/",
    )
  })
  @mode.define_mime("text/x-gas", @mode.ModeSpec::new("gas"))
}

///|
fn init {
  register()
}
