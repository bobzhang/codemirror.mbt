///|
priv struct Editor {
  grammar : @shared.Grammar
  js_mode : @mode.Mode
  mut local_state : &@mode.ModeState?
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  // The pin shares an already-started JavaScript state across grammar copies.
  { ..self, grammar: self.grammar.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.grammar.read(stream.string, stream.pos, pos => {
    let js_state = match self.local_state {
      Some(s) => s
      None => {
        let s = @mode.start_state(self.js_mode)
        self.local_state = Some(s)
        s
      }
    }
    stream.pos = pos
    let result = js_state.token(stream)
    let text = stream.string
    (stream.pos, result, @lexer.token_view(text[:], stream.start, stream.pos))
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pegjs", (config, _) => {
    let js_mode = @mode.get_mode(config, @mode.ModeSpec::new("javascript"))
    @mode.Mode::new("pegjs", _ => {
      let e : Editor = {
        grammar: @shared.Grammar::new(),
        js_mode,
        local_state: None,
      }
      e
    })
  })
}

///|
fn init {
  register()
}
