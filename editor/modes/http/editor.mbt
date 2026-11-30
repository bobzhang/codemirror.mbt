///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_token(stream.string, stream.pos, stream.sol())
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn blank_line(self) {
  self.0.blank_line()
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("http", (_, _) => {
    @mode.Mode::new("http", _ => EditorState(@shared.State::new()))
  })
  @mode.define_mime("message/http", @mode.ModeSpec::new("http"))
}

///|
fn init {
  register()
}
