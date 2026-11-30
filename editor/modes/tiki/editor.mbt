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
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(_, _, _) {
  Some(0)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tiki", (_, _) => {
    @mode.Mode::new(
      "tiki",
      _ => Editor::{ state: State::new(), },
      has_indent=true,
      electric_chars="/",
    )
  })
  @mode.define_mime("text/tiki", @mode.ModeSpec::new("tiki"))
}

///|
fn init {
  register()
}
