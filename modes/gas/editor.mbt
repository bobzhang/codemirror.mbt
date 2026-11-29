///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  @lexer.editor_token(stream, (input, pos) => self.read_token(input, pos))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("gas", (_, spec) => {
    let config = Config::for_architecture(
      spec.get_string("architecture").unwrap_or("x86"),
    )
    @mode.Mode::new(
      "gas",
      _ => {
        let state : State = { config, in_comment: false, }
        state
      },
      line_comment=config.line_comment,
      block_comment_start="/*",
      block_comment_end="*/",
    )
  })
  @mode.define_mime("text/x-gas", @mode.ModeSpec::new("gas"))
}

///|
fn init {
  register()
}
