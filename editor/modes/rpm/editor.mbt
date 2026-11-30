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
  let (end, style) = self.state.read_spec_for_editor(
    stream.string,
    stream.pos,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rpm-changes", (_, _) => {
    let read = @shared.changelog_reader_for_editor()
    @mode.Mode::stateless("rpm-changes", stream => {
      let (end, style) = read(stream.string, stream.pos, stream.sol())
      stream.pos = end
      style
    })
  })
  @mode.define_mime("text/x-rpm-changes", @mode.ModeSpec::new("rpm-changes"))
  @mode.define_mode("rpm-spec", (_, _) => {
    @mode.Mode::new("rpm-spec", _ => Editor::{ state: State::new(), })
  })
  @mode.define_mime("text/x-rpm-spec", @mode.ModeSpec::new("rpm-spec"))
}

///|
fn init {
  register()
}
