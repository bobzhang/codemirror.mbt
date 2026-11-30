///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read(stream.string, stream.pos, stream.start)
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ttcn", (_, spec) => {
    let template = @shared.State::with_options(
      key => spec.get(key),
      multi_line_strings=spec.get_bool("multiLineStrings"),
    )
    @mode.Mode::new(
      "ttcn",
      _ => EditorState(template.copy()),
      electric_chars="{}",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={ "fold": Json::string("brace") },
    )
  })
  for entry in @shared.mime_options() {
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
