///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string,
    stream.pos,
    stream.sol(),
    () => stream.indentation(),
    () => stream.column(),
    end => @js.to_lower(@js.str_slice(stream.string, stream.start, end)),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  Some(self.indent(text_after))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("fcl", (config, _) => {
    @mode.Mode::new(
      "fcl",
      base => State::new(indent_unit=config.indent_unit, base~),
      has_indent=true,
      electric_chars="ryk",
      block_comment_start="(*",
      block_comment_end="*)",
      line_comment="//",
      props={ "fold": Json::string("brace") },
    )
  })
  @mode.define_mime("text/x-fcl", @mode.ModeSpec::new("fcl"))
}

///|
fn init {
  register()
}
