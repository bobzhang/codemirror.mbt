///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string,
    stream.pos,
    stream.line_start,
    _ => 1,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("toml", (_, _) => @mode.Mode::new("toml", _ => State::new()))
  @mode.define_mime("text/x-toml", @mode.ModeSpec::new("toml"))
}

///|
fn init {
  register()
}
