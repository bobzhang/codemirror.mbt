///|
priv struct Editor {
  grammar : Grammar
  js_mode : @mode.Mode
  mut local_state : &@mode.ModeState?
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  // The pin shares an already-started JavaScript state across grammar copies.
  { ..self, grammar: { ..self.grammar, }, }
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
    let from = offset(text, stream.start)
    let end = offset(text, stream.pos).max(from)
    (stream.pos, result, text.unsafe_view(start=from, end~))
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("pegjs", (config, _) => {
    let js_mode = @mode.get_mode(config, @mode.ModeSpec::new("javascript"))
    @mode.Mode::new("pegjs", _ => {
      let e : Editor = { grammar: Grammar::new(), js_mode, local_state: None, }
      e
    })
  })
}

///|
fn init {
  register()
}
