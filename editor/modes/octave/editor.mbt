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
  let (end, style) = self.state.read_token(
    stream.string,
    stream.pos,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("octave", (_, _) => {
    @mode.Mode::new(
      "octave",
      _ => Editor::{ state: State::new(), },
      line_comment="%",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-octave", @mode.ModeSpec::new("octave"))
}

///|
fn init {
  register()
}
