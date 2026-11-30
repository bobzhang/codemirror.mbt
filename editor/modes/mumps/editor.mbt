///|
priv struct Editor {
  state : @shared.State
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
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("mumps", (_, _) => {
    @mode.Mode::new("mumps", _ => Editor::{ state: @shared.State::new(), })
  })
  @mode.define_mime("text/x-mumps", @mode.ModeSpec::new("mumps"))
}

///|
fn init {
  register()
}
