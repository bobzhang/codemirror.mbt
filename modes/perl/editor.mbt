///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let c : Cursor = {
    string: stream.string,
    start: stream.start,
    pos: stream.pos,
    origin: stream.line_start,
  }
  let style = run(self.tokenize, c, self)
  stream.pos = c.pos
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("perl", (_, _) => {
    @mode.Mode::new("perl", _ => State::new(), line_comment="#")
  })
  @mode.register_helper(
    "wordChars",
    "perl",
    @js.RegExp::new("[\\w$]").to_jsval(),
  )
  @mode.define_mime("text/x-perl", @mode.ModeSpec::new("perl"))
}

///|
fn init {
  register()
}
