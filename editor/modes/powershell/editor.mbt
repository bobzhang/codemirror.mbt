///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, return_stack: self.return_stack.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cursor : Cursor = {
    line: stream.string,
    pos: stream.pos,
    origin: stream.line_start,
  }
  let style = run(self.tokenize, cursor, self)
  stream.pos = cursor.pos
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("powershell", (_, _) => {
    @mode.Mode::new(
      "powershell",
      _ => State::new(),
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
