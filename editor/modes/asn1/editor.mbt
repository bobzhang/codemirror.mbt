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
  let (end, style) = self.state.read_token(stream.string, stream.pos, end => {
    @js.str_slice(stream.string, stream.start, end)
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("asn.1", (_, spec) => {
    let template = State::from_options(
      spec.options,
      multi_line_strings=spec.get_bool("multiLineStrings"),
    )
    @mode.Mode::new(
      "asn.1",
      _ => Editor::{ state: template.copy(), },
      electric_chars="{}",
      line_comment="--",
      props={ "fold": Json::string("brace") },
    )
  })
  for (mime, text) in @shared.mime_definitions() {
    @mode.define_mime(
      mime,
      @mode.ModeSpec::from_json(@json.parse(text) catch { _ => Json::null() }),
    )
  }
}

///|
fn init {
  register()
}
