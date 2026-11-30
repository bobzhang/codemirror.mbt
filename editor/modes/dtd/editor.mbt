///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, stream.start, _ => {
    1
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  Some(self.indent(text_after))
}

///|
pub fn dtd_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  // The JS mode factory shares its last token kind between states from this
  // mode instance. Their declaration depths and multiline contexts are independent.
  let last : Ref[Kind] = Ref(Unspecified)
  @mode.Mode::new(
    "dtd",
    base => {
      let s : State = {
        indent_unit: config.indent_unit,
        base,
        last,
        context: Base,
        depth: 0,
      }
      s
    },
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
