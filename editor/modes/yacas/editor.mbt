///|
priv struct EditorState {
  tokens : @shared.State
  indent_unit : Int32
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { ..self, tokens: self.tokens.copy(), }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.tokens.read_raw(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _line) {
  self.tokens.indent(text_after, unit=self.indent_unit)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("yacas", (config, _) => {
    @mode.Mode::new(
      "yacas",
      _ => {
        let editor : EditorState = {
          tokens: @shared.State::new(),
          indent_unit: config.indent_unit,
        }
        editor
      },
      has_indent=true,
      electric_chars="{}[]();",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
    )
  })
  @mode.define_mime("text/x-yacas", @mode.ModeSpec::new("yacas"))
}

///|
fn init {
  register()
}
