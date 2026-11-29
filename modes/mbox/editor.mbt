///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, stream.sol())
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn blank_line(self) {
  self.phase = Body
  None
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for w in rfc2822 {
    hint.push(@js.JsVal::from_string(w))
  }
  for w in rfc2822_no_email {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "mbox", hint)
  @mode.define_mode("mbox", (_, _) => @mode.Mode::new("mbox", _ => State::new()))
  @mode.define_mime("application/mbox", @mode.ModeSpec::new("mbox"))
}

///|
fn init {
  register()
}
