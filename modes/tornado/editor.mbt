///|
impl @mode.ModeState for InnerState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for InnerState with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("tornado:inner", (_, _) => {
    @mode.Mode::new("tornado:inner", _ => {
      let st : InnerState = { close: None, }
      st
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
