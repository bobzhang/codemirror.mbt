///|
priv struct Editor {
  state : @shared.State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  // CodeMirror 5's StringStream.next() consumes one UTF-16 code unit.
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    sol=stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  match key {
    "position" => Json::string(self.state.position())
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("properties", (_, _) => {
    @mode.Mode::new("properties", _ => Editor::{ state: @shared.State::new(), })
  })
  @mode.define_mime("text/x-properties", @mode.ModeSpec::new("properties"))
  @mode.define_mime("text/x-ini", @mode.ModeSpec::new("properties"))
}

///|
fn init {
  register()
}
