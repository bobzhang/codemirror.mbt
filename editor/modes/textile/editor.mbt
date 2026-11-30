///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, flags: self.flags.copy(), phrase_search: None, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cur : Cursor = { line: stream.string[:], pos: stream.pos, }
  let style = self.read(cur, stream.sol())
  stream.pos = cur.pos
  style
}

///|
impl @mode.ModeState for State with fn blank_line(self) {
  self.blank()
  None
}

///|
pub fn register() -> Unit {
  @mode.define_mode("textile", (_, _) => {
    @mode.Mode::new("textile", _ => State::new())
  })
  @mode.define_mime("text/x-textile", @mode.ModeSpec::new("textile"))
}

///|
fn init {
  register()
}
