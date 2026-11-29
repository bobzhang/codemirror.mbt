///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, stream.sol())
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn blank_line(self) {
  self.phase = Body
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("http", (_, _) => @mode.Mode::new("http", _ => State::new()))
  @mode.define_mime("message/http", @mode.ModeSpec::new("http"))
}

///|
fn init {
  register()
}
