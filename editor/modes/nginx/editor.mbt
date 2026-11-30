///|
priv struct EditorState {
  tokens : State
  base : Int32
  indent_unit : Int32
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { ..self, tokens: self.tokens.copy(), }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.tokens.read_token(
    stream.string,
    stream.pos,
    stream.start,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _) {
  Some(self.base + self.tokens.indent_depth(text_after) * self.indent_unit)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("nginx", (config, _) => {
    @mode.Mode::new(
      "nginx",
      base => {
        let state : EditorState = {
          tokens: State::new(),
          base,
          indent_unit: config.indent_unit,
        }
        state
      },
      has_indent=true,
      electric_chars="}",
    )
  })
  @mode.define_mime("text/x-nginx-conf", @mode.ModeSpec::new("nginx"))
}

///|
fn init {
  register()
}
