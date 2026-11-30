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
  let (end, style) = self.state.read_token(stream.string, stream.pos, (_, end) => {
    @js.to_lower(@js.str_slice(stream.string, stream.start, end))
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mime("text/mirc", @mode.ModeSpec::new("mirc"))
  @mode.define_mode("mirc", (_, _) => {
    @mode.Mode::new("mirc", _ => Editor::{ state: State::new(), })
  })
}

///|
fn init {
  register()
}
