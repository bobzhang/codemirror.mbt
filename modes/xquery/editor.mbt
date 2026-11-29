///|
priv struct EditorState {
  state : State
  // Copies share lookahead for one immutable line, independent of lexical state.
  boundaries : Ref[QuoteBoundaries?]
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { ..self, state: { ..self.state, stack: self.state.stack.copy(), }, }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let cursor : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
    quote_end: (quote, from) => {
      let boundaries = match self.boundaries.val {
        Some(saved) if physical_equal(saved.line, stream.string) => saved
        _ => {
          let fresh = QuoteBoundaries::new(stream.string)
          self.boundaries.val = Some(fresh)
          fresh
        }
      }
      boundaries.next(quote, from)
    },
  }
  let style = self.state.read(cursor)
  stream.pos = cursor.pos
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("xquery", (_, _) => {
    @mode.Mode::new(
      "xquery",
      _ => ({ state: State::new(), boundaries: { val: None, }, } : EditorState),
      block_comment_start="(:",
      block_comment_end=":)",
    )
  })
  @mode.define_mime("application/xquery", @mode.ModeSpec::new("xquery"))
}

///|
fn init {
  register()
}
