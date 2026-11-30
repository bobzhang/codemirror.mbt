///|
priv struct Editor {
  state : @shared.State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_token(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("solr", (_, _) => {
    @mode.Mode::new("solr", _ => Editor::{ state: @shared.State::new(), })
  })
  @mode.define_mime("text/x-solr", @mode.ModeSpec::new("solr"))
}

///|
fn init {
  register()
}
