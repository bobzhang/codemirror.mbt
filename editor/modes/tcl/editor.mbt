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
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tcl", (_, _) => {
    @mode.Mode::new(
      "tcl",
      _ => Editor::{ state: State::new(), },
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-tcl", @mode.ModeSpec::new("tcl"))
}

///|
fn init {
  register()
}
