///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, stream.start, _ => 1)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [builtin_array, type_array, keyword_array, atom_array] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "webidl", hint)
  @mode.define_mode("webidl", (_, _) => {
    @mode.Mode::new("webidl", _ => State::new())
  })
  @mode.define_mime("text/x-webidl", @mode.ModeSpec::new("webidl"))
}

///|
fn init {
  register()
}
