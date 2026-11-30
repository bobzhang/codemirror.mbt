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
pub fn register() -> Unit {
  @mode.define_mode("octave", (_, _) => {
    @mode.Mode::new("octave", _ => State::new(), line_comment="%", props={
      "fold": Json::string("indent"),
    })
  })
  @mode.define_mime("text/x-octave", @mode.ModeSpec::new("octave"))
}

///|
fn init {
  register()
}
