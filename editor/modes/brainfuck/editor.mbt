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
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    sol=stream.sol(),
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("brainfuck", (_, _) => {
    @mode.Mode::new("brainfuck", _ => Editor::{ state: @shared.State::new(), })
  })
  @mode.define_mime("text/x-brainfuck", @mode.ModeSpec::new("brainfuck"))
}

///|
fn init {
  register()
}
