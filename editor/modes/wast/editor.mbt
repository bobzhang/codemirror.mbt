///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_token(stream.string, stream.pos, () => {
    stream.indentation()
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _line) {
  self.0.indent(text_after)
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  self.0.get_property(key)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("wast", (config, _) => {
    @mode.Mode::new(
      "wast",
      _ => EditorState(@shared.State::new(indent_unit=config.indent_unit)),
      has_indent=true,
      has_inner_mode=true,
    )
  })
  @mode.define_mime("text/webassembly", @mode.ModeSpec::new("wast"))
}

///|
fn init {
  register()
}
