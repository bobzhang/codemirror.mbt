///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  // CodeMirror 5's StringStream.next() consumes one UTF-16 code unit.
  let (end, style) = self.read_token(stream.string, stream.pos, stream.sol(), (
    _,
    start,
  ) => start + 1)
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "position" => Json::string(self.position)
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("properties", (_, _) => {
    @mode.Mode::new("properties", _ => State::new())
  })
  @mode.define_mime("text/x-properties", @mode.ModeSpec::new("properties"))
  @mode.define_mime("text/x-ini", @mode.ModeSpec::new("properties"))
}

///|
fn init {
  register()
}
