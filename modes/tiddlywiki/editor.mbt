///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(
    stream.string,
    stream.pos,
    stream.start,
    stream.line_start,
    None,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tiddlywiki", (_, _) => {
    @mode.Mode::new("tiddlywiki", _ => State::new())
  })
  @mode.define_mime("text/x-tiddlywiki", @mode.ModeSpec::new("tiddlywiki"))
}

///|
fn init {
  register()
}
