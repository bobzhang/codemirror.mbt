///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, stack: self.stack.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cursor : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
    quote_end: (quote, from) => next_quote_boundary(stream.string, quote, from),
  }
  let style = self.read(cursor)
  stream.pos = cursor.pos
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("xquery", (_, _) => {
    @mode.Mode::new(
      "xquery",
      _ => State::new(),
      block_comment_start="(:",
      block_comment_end=":)",
    )
  })
  @mode.define_mime("application/xquery", @mode.ModeSpec::new("xquery"))
}

///|
fn init {
  register()
}
