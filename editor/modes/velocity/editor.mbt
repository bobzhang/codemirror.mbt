///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read(stream.string, stream.pos, stream.start)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("velocity", (_, _) => {
    @mode.Mode::new(
      "velocity",
      _ => EditorState(@shared.State::new()),
      block_comment_start="#*",
      block_comment_end="*#",
      line_comment="##",
      props={ "fold": Json::string("velocity") },
    )
  })
  @mode.define_mime("text/velocity", @mode.ModeSpec::new("velocity"))
}

///|
fn init {
  register()
}
