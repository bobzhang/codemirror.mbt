///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(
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
impl @mode.ModeState for State with fn indent(self, text_after, _) {
  Some(self.indent(text_after))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("vhdl", (config, spec) => {
    let multi_line_strings = spec.get_bool("multiLineStrings")
    @mode.Mode::new(
      "vhdl",
      base => {
        State::new(indent_unit=config.indent_unit, base~, multi_line_strings~)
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
