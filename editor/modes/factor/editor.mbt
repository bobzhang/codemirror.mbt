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
  let (end, style) = self.state.read_code_unit(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  match key {
    "state" => Json::string(self.state.phase_name())
    "stack" => Json::array([])
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("factor", (_, _) => {
    @mode.Mode::new(
      "factor",
      _ => Editor::{ state: State::new(), },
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
