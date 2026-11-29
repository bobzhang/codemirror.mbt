///|
impl @mode.ModeState for State with fn copy(self) {
  { tokens: self.tokens.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
    _ => 1,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "tokens" => Json::number(self.tokens.length().to_double())
    _ => Json::null()
  }
}

///|
pub fn shell_mode(
  _config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new("shell", _ => State::new(), line_comment="#", props={
    "closeBrackets": Json::string("()[]{}''\"\"``"),
    "fold": Json::string("brace"),
  })
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [common_atoms, common_keywords, common_commands] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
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
