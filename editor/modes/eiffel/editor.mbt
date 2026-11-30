///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_code_unit_token(
    stream.string,
    stream.start,
    stream.pos,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("eiffel", (_, _) => {
    @mode.Mode::new(
      "eiffel",
      _ => EditorState(@shared.State::new()),
      line_comment="--",
    )
  })
  @mode.define_mime("text/x-eiffel", @mode.ModeSpec::new("eiffel"))
}

///|
fn init {
  register()
}
