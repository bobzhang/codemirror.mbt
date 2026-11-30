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
    stream.string[:],
    stream.pos,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn blank_line(self) {
  self.state.blank()
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("textile", (_, _) => {
    @mode.Mode::new("textile", _ => Editor::{ state: State::new(), })
  })
  @mode.define_mime("text/x-textile", @mode.ModeSpec::new("textile"))
}

///|
fn init {
  register()
}
