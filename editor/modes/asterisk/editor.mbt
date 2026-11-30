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
    current=end => @js.str_slice(stream.string, stream.start, end),
    lower=@js.to_lower,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("asterisk", (_, _) => {
    @mode.Mode::new(
      "asterisk",
      _ => Editor::{ state: State::new(), },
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
