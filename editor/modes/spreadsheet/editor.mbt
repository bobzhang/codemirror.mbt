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
  let (end, style) = self.state.read_code_unit(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("spreadsheet", (_, _) => {
    @mode.Mode::new("spreadsheet", _ => Editor::{ state: State::new(), })
  })
  @mode.define_mime("text/x-spreadsheet", @mode.ModeSpec::new("spreadsheet"))
}

///|
fn init {
  register()
}
