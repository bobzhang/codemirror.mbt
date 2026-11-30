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
    stream.string,
    stream.pos,
    stream.start,
    () => stream.column() == stream.indentation(),
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sas", (_, _) => {
    @mode.Mode::new(
      "sas",
      _ => Editor::{ state: State::new(), },
      block_comment_start="/*",
      block_comment_end="*/",
    )
  })
  @mode.define_mime("text/x-sas", @mode.ModeSpec::new("sas"))
}

///|
fn init {
  register()
}
