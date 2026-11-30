///|
impl @mode.ModeState for DjangoState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for DjangoState with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("django:inner", (_, _) => {
    @mode.Mode::new(
      "django:inner",
      _ => DjangoState::new(),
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
