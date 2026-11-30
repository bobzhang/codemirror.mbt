///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_code_unit(
    stream.string[:],
    stream.pos,
    stream.sol(),
    () => stream.indentation(),
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("yaml", (_, _) => {
    @mode.Mode::new(
      "yaml",
      _ => Editor::{ state: State::new(), },
      line_comment="#",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-yaml", @mode.ModeSpec::new("yaml"))
  @mode.define_mime("text/yaml", @mode.ModeSpec::new("yaml"))
}

///|
fn init {
  register()
}
