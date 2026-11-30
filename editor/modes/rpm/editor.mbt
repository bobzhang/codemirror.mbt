///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
fn read(state : State, stream : @mode.StringStream) -> String? {
  let (end, style) = state.read_for_editor(
    stream.string,
    stream.pos,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  read(self.state, stream)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rpm-changes", (_, _) => {
    let state = State::new(format=Changes)
    @mode.Mode::stateless("rpm-changes", stream => read(state, stream))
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
