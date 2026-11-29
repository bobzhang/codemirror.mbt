///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string,
    stream.pos,
    _ => 1,
    end => @js.str_slice(stream.string, stream.start, end),
    @js.to_lower,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("asterisk", (_, _) => {
    @mode.Mode::new(
      "asterisk",
      _ => State::new(),
      block_comment_start=";--",
      block_comment_end="--;",
      line_comment=";",
    )
  })
  @mode.define_mime("text/x-asterisk", @mode.ModeSpec::new("asterisk"))
}

///|
fn init {
  register()
}
