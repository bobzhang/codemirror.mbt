///|
priv struct EditorState {
  tokens : State
  indent_unit : Int32
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { ..self, tokens: self.tokens.copy(), }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.tokens.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _line) {
  Some(self.tokens.indent(text_after, self.indent_unit))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sieve", (config, _) => {
    @mode.Mode::new(
      "sieve",
      _ => {
        let state : EditorState = {
          tokens: State::new(),
          indent_unit: config.indent_unit,
        }
        state
      },
      has_indent=true,
      electric_chars="}",
    )
  })
  @mode.define_mime("application/sieve", @mode.ModeSpec::new("sieve"))
}

///|
fn init {
  register()
}
