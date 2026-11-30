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
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  match key {
    "tokens" => Json::number(self.state.depth().to_double())
    _ => Json::null()
  }
}

///|
pub fn shell_mode(
  _config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "shell",
    _ => Editor::{ state: State::new(), },
    line_comment="#",
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "fold": Json::string("brace"),
    },
  )
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for w in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "shell", hint)
  @mode.define_mode("shell", shell_mode)
  @mode.define_mime("text/x-sh", @mode.ModeSpec::new("shell"))
  @mode.define_mime("application/x-sh", @mode.ModeSpec::new("shell"))
}

///|
fn init {
  register()
}
