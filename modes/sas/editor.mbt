///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cur : Cursor = { line: stream.string, pos: stream.pos, space_miss: None, }
  let style = self.read(cur, stream.start, () => {
    stream.column() == stream.indentation()
  })
  stream.pos = cur.pos
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sas", (_, _) => {
    @mode.Mode::new(
      "sas",
      _ => State::new(),
      block_comment_start="/*",
      block_comment_end="*/",
    )
  })
  @mode.define_mime("text/x-sas", @mode.ModeSpec::new("sas"))
}

///|
fn init {
  register()
}
