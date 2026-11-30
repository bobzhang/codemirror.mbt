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
    stream.line_start,
  )
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("powershell", (_, _) => {
    @mode.Mode::new(
      "powershell",
      _ => Editor::{ state: State::new(), },
      block_comment_start="<#",
      block_comment_end="#>",
      line_comment="#",
      props={ "fold": Json::string("brace") },
    )
  })
  @mode.define_mime(
    "application/x-powershell",
    @mode.ModeSpec::new("powershell"),
  )
}

///|
fn init {
  register()
}
