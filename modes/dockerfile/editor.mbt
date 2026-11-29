///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, pending: self.pending.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, stream.sol())
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "state" =>
      Json::string(
        match self.phase {
          Start => "start"
          From => "from"
          Arguments => "arguments"
          ArrayForm => "array"
          Expose => "expose"
          Quoted(c) => if c == '\'' { "single" } else { "double" }
        },
      )
    "stack" =>
      Json::array(
        if self.phase is Quoted(_) {
          [Json::string("arguments")]
        } else {
          []
        },
      )
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("dockerfile", (_, _) => {
    @mode.Mode::new(
      "dockerfile",
      _ => State::new(),
      has_inner_mode=true,
      has_indent=true,
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-dockerfile", @mode.ModeSpec::new("dockerfile"))
}

///|
fn init {
  register()
}
