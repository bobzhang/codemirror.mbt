///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let c = @basic.Cursor::new(stream.string, pos=stream.pos, start=stream.start)
  let style = self.read(c, stream.sol())
  stream.pos = c.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, after, _) {
  Some(self.indent(after))
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for
    list in [
      opening_keywords, middle_keywords, end_keywords, operator_keywords, common_keywords,
      common_types,
    ] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "vb", hint)
  @mode.define_mode("vb", (config, spec) => {
    let single_line_string_errors = spec.get_bool("singleLineStringErrors")
    @mode.Mode::new(
      "vb",
      _ => {
        State::new(indent_unit=config.indent_unit, single_line_string_errors~)
      },
      has_indent=true,
      electric_chars="dDpPtTfFeE ",
      line_comment="'",
    )
  })
  @mode.define_mime("text/x-vb", @mode.ModeSpec::new("vb"))
}

///|
fn init {
  register()
}
