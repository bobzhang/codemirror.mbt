///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy_for_editor(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_token(
    stream.string,
    stream.pos,
    stream.start,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("elm", (_, _) => {
    @mode.Mode::new(
      "elm",
      _ => Editor::{ state: State::new(), },
      line_comment="--",
    )
  })
  @mode.define_mime("text/x-elm", @mode.ModeSpec::new("elm"))
}

///|
fn init {
  register()
}
