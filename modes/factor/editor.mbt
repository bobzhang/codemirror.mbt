///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, pending: self.pending.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos)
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
          Vocabulary => "vocabulary"
          StringLiteral => "string"
          StringBlock => "string2"
          TripleString => "string3"
          Stack => "stack"
        },
      )
    "stack" => Json::array([])
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("factor", (_, _) => {
    @mode.Mode::new(
      "factor",
      _ => State::new(),
      has_indent=true,
      has_inner_mode=true,
      line_comment="!",
    )
  })
  @mode.define_mime("text/x-factor", @mode.ModeSpec::new("factor"))
}

///|
fn init {
  register()
}
