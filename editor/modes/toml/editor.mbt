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
    stream.line_start,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("toml", (_, _) => {
    @mode.Mode::new("toml", _ => Editor::{ state: State::new(), })
  })
  @mode.define_mime("text/x-toml", @mode.ModeSpec::new("toml"))
}

///|
fn init {
  register()
}
