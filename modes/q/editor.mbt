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
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(_, _, _) {
  // The pinned mode never sets its punctuation marker, so its indentation
  // context stays empty for every token.
  Some(0)
}

///|
pub fn q_mode(_config : @mode.ModeConfig, _spec : @mode.ModeSpec) -> @mode.Mode {
  @mode.Mode::new("q", _ => State::new(), has_indent=true)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("q", q_mode)
  @mode.define_mime("text/x-q", @mode.ModeSpec::new("q"))
}

///|
fn init {
  register()
}
