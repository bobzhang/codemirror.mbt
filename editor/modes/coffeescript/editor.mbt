///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy_for_editor())
}

///|
impl @mode.ModeState for EditorState with fn token(self, s) {
  let (end, style) = self.0.read_raw(
    s.string,
    s.start,
    s.pos,
    origin=s.line_start,
    indentation=() => s.indentation(),
    column=() => s.column(),
  )
  s.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text, _) {
  Some(self.0.indent_before(text.get(0)))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("coffeescript", (config, spec) => {
    let single_line_string_errors = spec.get_bool("singleLineStringErrors")
    @mode.Mode::new(
      "coffeescript",
      base => {
        EditorState(
          @shared.State::new(
            indent_unit=config.indent_unit,
            base~,
            single_line_string_errors~,
          ),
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
