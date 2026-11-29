///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, _ => 1, end => {
    @js.str_slice(stream.string, stream.start, end)
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("asn.1", (_, spec) => {
    let styles = styles_from_spec(spec.options)
    let multiline = spec.get_bool("multiLineStrings")
    @mode.Mode::new(
      "asn.1",
      _ => State::{ styles, multiline, quote: None, },
      electric_chars="{}",
      line_comment="--",
      props={ "fold": Json::string("brace") },
    )
  })
  for (mime, text) in mime_specs {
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
