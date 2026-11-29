///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, stream.sol())
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(_, _, _) {
  Some(0)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tiki", (_, _) => {
    @mode.Mode::new(
      "tiki",
      _ => State::new(),
      has_indent=true,
      electric_chars="/",
    )
  })
  @mode.define_mime("text/tiki", @mode.ModeSpec::new("tiki"))
}

///|
fn init {
  register()
}
