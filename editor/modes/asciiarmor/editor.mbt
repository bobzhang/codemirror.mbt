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
    sol=stream.sol(),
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
  @mode.define_mode("asciiarmor", (_, _) => {
    @mode.Mode::new("asciiarmor", _ => Editor::{ state: State::new(), })
  })
  for
    mime in [
      "application/pgp", "application/pgp-encrypted", "application/pgp-keys", "application/pgp-signature",
    ] {
    @mode.define_mime(mime, @mode.ModeSpec::new("asciiarmor"))
  }
}

///|
fn init {
  register()
}
