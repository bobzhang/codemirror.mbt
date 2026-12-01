///|
priv struct Editor {
  lex : @shared.State
  unit : Int32
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, lex: self.lex.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.lex.read_raw(
    stream.string,
    stream.start,
    stream.pos,
    line_start=stream.line_start,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _) {
  Some(self.lex.indent(text_after, unit=self.unit))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("crystal", (config, _) => {
    @mode.Mode::new(
      "crystal",
      _ => Editor::{ lex: @shared.State::new(), unit: config.indent_unit, },
      has_indent=true,
      electric_input=@mode.ElectricInput::new(
        "(?:\\)|\\}|\\]|end|else|elsif|rescue|ensure)$",
      ),
      line_comment="#",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-crystal", @mode.ModeSpec::new("crystal"))
}

///|
fn init {
  register()
}
