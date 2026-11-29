///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  // CodeMirror's current() uses stream.start, including in nested modes.
  // Its slice may contain half of a scalar, and uses JS case conversion.
  let (end, style) = self.read_token(stream.string, stream.pos, _ => 1, end => {
    @js.to_lower(@js.str_slice(stream.string, stream.start, end))
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pascal", (_, _) => {
    @mode.Mode::new("pascal", _ => State::new(), electric_chars="{}")
  })
  @mode.define_mime("text/x-pascal", @mode.ModeSpec::new("pascal"))
}

///|
fn init {
  register()
}
