///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, editor) {
  let stream : Cursor = {
    line: editor.string,
    pos: editor.pos,
    start: editor.start,
    line_start: editor.line_start,
    width: _ => 1,
    slice: (a, b) => @js.str_slice(editor.string, a, b),
    column: _ => editor.column(),
    indentation: () => editor.indentation(),
  }
  let style = self.read(stream)
  editor.pos = stream.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text, _) {
  Some(self.indent_before(text.get(0)))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("coffeescript", (config, spec) => {
    let single_line_string_errors = spec.get_bool("singleLineStringErrors")
    @mode.Mode::new(
      "coffeescript",
      base => {
        State::new(
          indent_unit=config.indent_unit,
          base~,
          single_line_string_errors~,
        )
      },
      has_indent=true,
      line_comment="#",
      props={ "fold": Json::string("indent") },
    )
  })
  for
    mime in [
      "application/vnd.coffeescript", "text/x-coffeescript", "text/coffeescript",
    ] {
    @mode.define_mime(mime, @mode.ModeSpec::new("coffeescript"))
  }
}

///|
fn init {
  register()
}
