///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, stream.start)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ttcn", (_, spec) => {
    let conf = @ttcn_vocab.Config::new(
      classes,
      key => spec.get(key),
      spec.get_bool("multiLineStrings"),
    )
    @mode.Mode::new(
      "ttcn",
      _ => {
        let state : State = { conf, phase: Base, }
        state
      },
      electric_chars="{}",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={ "fold": Json::string("brace") },
    )
  })
  for entry in mime_specs {
    let (mime, text) = entry
    @mode.define_mime(
      mime,
      @mode.ModeSpec::from_json(@json.parse(text) catch { _ => Json::null() }),
    )
  }
  for entry in hint_words {
    let (name, ws) = entry
    let hint = @js.JsVal::array()
    for w in ws {
      hint.push(@js.JsVal::from_string(w))
    }
    @mode.register_helper("hintWords", name, hint)
  }
}

///|
fn init {
  register()
}
