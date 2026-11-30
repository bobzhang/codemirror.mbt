///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_token(
    stream.string,
    stream.pos,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn blank_line(self) {
  ignore(self.state.tokenize_line(""))
  None
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for w in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "mbox", hint)
  @mode.define_mode("mbox", (_, _) => {
    @mode.Mode::new("mbox", _ => Editor::{ state: State::new(), })
  })
  @mode.define_mime("application/mbox", @mode.ModeSpec::new("mbox"))
}

///|
fn init {
  register()
}
