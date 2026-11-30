///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, stream.start)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tcl", (_, _) => {
    @mode.Mode::new("tcl", _ => State::new(), line_comment="#")
  })
  @mode.define_mime("text/x-tcl", @mode.ModeSpec::new("tcl"))
}

///|
fn init {
  register()
}
