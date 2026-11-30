///|
// The browser mode exposes startState and copyState. Highlighting itself
// does not depend on the position of a term in a triple.
priv enum EditorState {
  Ready
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  self
}

///|
impl @mode.ModeState for EditorState with fn token(_self, stream) {
  let (end, style) = @shared.read_code_unit(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ntriples", (_, _) => {
    @mode.Mode::new("ntriples", _ => EditorState::Ready)
  })
  for mime in ["application/n-triples", "application/n-quads", "text/n-triples"] {
    @mode.define_mime(mime, @mode.ModeSpec::new("ntriples"))
  }
}

///|
fn init {
  register()
}
