///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy_for_editor())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read(
    stream.string,
    stream.start,
    stream.pos,
    stream.line_start,
    () => stream.indentation(),
    () => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _) {
  Some(self.0.indent(text_after))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("vhdl", (config, spec) => {
    let multi_line_strings = spec.get_bool("multiLineStrings")
    @mode.Mode::new(
      "vhdl",
      base => {
        EditorState(
          @shared.State::new(
            indent_unit=config.indent_unit,
            base~,
            multi_line_strings~,
          ),
        )
      },
      has_indent=true,
      electric_chars="{}",
    )
  })
  @mode.define_mime("text/x-vhdl", @mode.ModeSpec::new("vhdl"))
}

///|
fn init {
  register()
}
