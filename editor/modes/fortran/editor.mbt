///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  @lexer.editor_token(stream, (input, pos) => self.0.read_token(input, pos))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("fortran", (_, _) => {
    @mode.Mode::new("fortran", _ => EditorState(@shared.State::new()))
  })
  @mode.define_mime("text/x-fortran", @mode.ModeSpec::new("fortran"))
}

///|
fn init {
  register()
}
