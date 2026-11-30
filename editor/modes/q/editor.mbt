///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(_, _, _) {
  // The pinned mode never sets its punctuation marker, so its indentation
  // context stays empty for every token.
  Some(0)
}

///|
pub fn q_mode(_config : @mode.ModeConfig, _spec : @mode.ModeSpec) -> @mode.Mode {
  @mode.Mode::new("q", _ => Editor::{ state: State::new(), }, has_indent=true)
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
