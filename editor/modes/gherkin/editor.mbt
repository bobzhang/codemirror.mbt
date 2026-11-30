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
    stream.pos,
    sol=stream.sol(),
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("gherkin", (_, _) => {
    @mode.Mode::new("gherkin", _ => EditorState(@shared.State::new()))
  })
  @mode.define_mime("text/x-feature", @mode.ModeSpec::new("gherkin"))
}

///|
fn init {
  register()
}
