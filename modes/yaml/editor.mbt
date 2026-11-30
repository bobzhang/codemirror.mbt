///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, editor_key_search: { val: None, }, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string[:],
    stream.pos,
    stream.sol(),
    () => stream.indentation(),
    _ => 1,
  )
  if end >= stream.string.length() {
    self.editor_key_search.val = None
  }
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("yaml", (_, _) => {
    @mode.Mode::new("yaml", _ => State::new(), line_comment="#", props={
      "fold": Json::string("indent"),
    })
  })
  @mode.define_mime("text/x-yaml", @mode.ModeSpec::new("yaml"))
  @mode.define_mime("text/yaml", @mode.ModeSpec::new("yaml"))
}

///|
fn init {
  register()
}
