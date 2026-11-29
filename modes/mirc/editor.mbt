///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, (_, end) => {
    @js.to_lower(@js.str_slice(stream.string, stream.start, end))
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mime("text/mirc", @mode.ModeSpec::new("mirc"))
  @mode.define_mode("mirc", (_, _) => @mode.Mode::new("mirc", _ => State::new()))
}

///|
fn init {
  register()
}
