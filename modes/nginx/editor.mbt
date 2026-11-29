///|
priv struct EditorState {
  tokens : State
  base : Int32
  indent_unit : Int32
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { ..self, tokens: { ..self.tokens, stack: self.tokens.stack.copy(), }, }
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
  let mut depth = self.tokens.stack.length()
  if text_after.get(0) == Some('}') {
    depth -= if self.tokens.stack.last() is Some(Rule) { 2 } else { 1 }
  }
  Some(self.base + depth * self.indent_unit)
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
