///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy_for_editor(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_token(
    stream.string,
    stream.pos,
    stream.start,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _line) {
  Some(self.state.indent(text_after))
}

///|
pub fn dtd_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  // The JS mode factory shares its last token kind between states from this
  // mode instance. Their declaration depths and multiline contexts are independent.
  let template = State::new(indent_unit=config.indent_unit)
  @mode.Mode::new(
    "dtd",
    base => Editor::{ state: template.new_document(base~), },
    has_indent=true,
    electric_chars="]>",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("dtd", dtd_mode)
  @mode.define_mime("application/xml-dtd", @mode.ModeSpec::new("dtd"))
}

///|
fn init {
  register()
}
