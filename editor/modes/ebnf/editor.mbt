///|
priv struct EditorState {
  grammar : State
  braces_mode : @mode.Mode?
  mut child : &@mode.ModeState?
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  {
    ..self,
    grammar: self.grammar.copy(braces_mode=None),
    // The original editor shallow-copies its embedded mode state.
  }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let nested = self.braces_mode.map(mode => {
    _ => {
      let state = match self.child {
        Some(s) => s
        None => {
          let s = @mode.start_state(mode)
          self.child = Some(s)
          s
        }
      }
      let style = state.token(stream)
      (
        stream.pos,
        style,
        @lexer.token_view(stream.string[:], stream.start, stream.pos),
      )
    }
  })
  let (end, style) = self.grammar.read_code_unit(
    stream.string,
    stream.pos,
    nested?,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ebnf", (config, _) => {
    let braces_mode = match config.extra.get("bracesMode") {
      Some(Null) | None => None
      Some(j) => Some(@mode.get_mode(config, @mode.ModeSpec::from_json(j)))
    }
    @mode.Mode::new("ebnf", _ => {
      ({ grammar: State::new(), braces_mode, child: None, } : EditorState)
    })
  })
  @mode.define_mime("text/x-ebnf", @mode.ModeSpec::new("ebnf"))
}

///|
fn init {
  register()
}
