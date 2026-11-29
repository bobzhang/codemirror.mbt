///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, stream.sol(), _ => {
    1
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn blank_line(self) {
  self.blank()
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("asciiarmor", (_, _) => {
    @mode.Mode::new("asciiarmor", _ => State::new())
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
