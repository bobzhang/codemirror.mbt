///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, _ => 1)
  stream.pos = if style == Some("operator") && end > stream.pos + 1 {
    stream.pos + 1
  } else {
    end
  }
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("mathematica", (_, _) => {
    @mode.Mode::new(
      "mathematica",
      _ => State::new(),
      block_comment_start="(*",
      block_comment_end="*)",
    )
  })
  @mode.define_mime("text/x-mathematica", @mode.ModeSpec::new("mathematica"))
}

///|
fn init {
  register()
}
