///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let c = @basic.Cursor::new(stream.string, pos=stream.pos, start=stream.start)
  let style = self.0.read(c, stream.sol())
  stream.pos = c.pos
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, after, _) {
  Some(self.0.indent(after))
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for word in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(word))
  }
  @mode.register_helper("hintWords", "vb", hint)
  @mode.define_mode("vb", (config, spec) => {
    let single_line_string_errors = spec.get_bool("singleLineStringErrors")
    @mode.Mode::new(
      "vb",
      _ => {
        EditorState(
          @shared.State::new(
            indent_unit=config.indent_unit,
            single_line_string_errors~,
          ),
        )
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
