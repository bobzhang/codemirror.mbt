///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read(stream.string, stream.pos, stream.sol())
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  self.0.get_property(key)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("dockerfile", (_, _) => {
    @mode.Mode::new(
      "dockerfile",
      _ => EditorState(@shared.State::new()),
      has_inner_mode=true,
      has_indent=true,
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-dockerfile", @mode.ModeSpec::new("dockerfile"))
}

///|
fn init {
  register()
}
