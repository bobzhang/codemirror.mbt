///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, indent_stack: self.indent_stack.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, () => {
    stream.indentation()
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  self.indent(text_after)
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "state" => Json::string(if self.comment { "comment" } else { "start" })
    "stack" => Json::array([])
    "indent" =>
      Json::array(self.indent_stack.map(n => Json::number(n.to_double())))
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("wast", (config, _) => {
    @mode.Mode::new(
      "wast",
      _ => State::new(indent_unit=config.indent_unit),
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
