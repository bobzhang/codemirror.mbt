///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("solr", (_, _) => @mode.Mode::new("solr", _ => State::new()))
  @mode.define_mime("text/x-solr", @mode.ModeSpec::new("solr"))
}

///|
fn init {
  register()
}
