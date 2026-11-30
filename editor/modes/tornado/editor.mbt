///|
priv struct Editor {
  state : @shared.InnerState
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
  @mode.define_mode("tornado:inner", (_, _) => {
    @mode.Mode::new("tornado:inner", _ => Editor::{
      state: @shared.InnerState::new(),
    })
  })
  @mode.define_mode("tornado", (config, _) => {
    @mode.overlay_mode(
      @mode.get_mode(config, @mode.ModeSpec::new("text/html")),
      @mode.get_mode(config, @mode.ModeSpec::new("tornado:inner")),
    )
  })
  @mode.define_mime("text/x-tornado", @mode.ModeSpec::new("tornado"))
}

///|
fn init {
  register()
}
