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
  let (end, style) = self.state.read_token(stream.string, stream.pos)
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
      _ => Editor::{ state: State::new(), },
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
