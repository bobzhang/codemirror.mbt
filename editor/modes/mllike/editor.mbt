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
  @mode.define_mode("mllike", (_, spec) => {
    let slash_comments = spec.get_bool("slashComments")
    let template = State::from_options(spec.get("extraWords"), slash_comments)
    let hint = @js.JsVal::array()
    for k in template.hint_words() {
      hint.push(@js.JsVal::from_string(k))
    }
    @mode.register_helper("hintWords", "mllike", hint)
    @mode.Mode::new(
      "mllike",
      _ => Editor::{ state: template.copy(), },
      block_comment_start="(*",
      block_comment_end="*)",
      line_comment?=if slash_comments { Some("//") } else { None },
    )
  })
  for (mime, spec) in @shared.standard_specs() {
    @mode.define_mime(mime, @mode.ModeSpec::from_json(spec))
  }
}

///|
fn init {
  register()
}
