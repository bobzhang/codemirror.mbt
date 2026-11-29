///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, stream.line_start, () => {
    stream.column()
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("jinja2", (_, _) => {
    @mode.Mode::new(
      "jinja2",
      _ => State::new(),
      block_comment_start="{#",
      block_comment_end="#}",
      line_comment="##",
    )
  })
  @mode.define_mime("text/jinja2", @mode.ModeSpec::new("jinja2"))
}

///|
fn init {
  register()
}
