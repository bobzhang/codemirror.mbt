///|
priv struct Editor(@shared.Overlay)

///|
impl @mode.ModeState for Editor with fn copy(self) {
  Editor(self.0.copy())
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.0.read(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("django:inner", (_, _) => {
    @mode.Mode::new(
      "django:inner",
      _ => Editor(@shared.Overlay::new()),
      block_comment_start="{% comment %}",
      block_comment_end="{% endcomment %}",
    )
  })
  @mode.define_mode("django", (config, _) => {
    @mode.overlay_mode(
      @mode.get_mode(config, @mode.ModeSpec::new("text/html")),
      @mode.get_mode(config, @mode.ModeSpec::new("django:inner")),
    )
  })
  @mode.define_mime("text/x-django", @mode.ModeSpec::new("django"))
}

///|
fn init {
  register()
}
