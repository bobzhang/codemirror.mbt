///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_raw(stream.string, stream.start, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for word in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(word))
  }
  @mode.register_helper("hintWords", "webidl", hint)
  @mode.define_mode("webidl", (_, _) => {
    @mode.Mode::new("webidl", _ => EditorState(@shared.State::new()))
  })
  @mode.define_mime("text/x-webidl", @mode.ModeSpec::new("webidl"))
}

///|
fn init {
  register()
}
