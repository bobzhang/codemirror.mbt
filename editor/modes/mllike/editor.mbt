///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, end => {
    @js.str_slice(stream.string, stream.start, end)
  })
  stream.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("mllike", (_, spec) => {
    let config = Config::new(
      spec.get("extraWords"),
      spec.get_bool("slashComments"),
    )
    let hint = @js.JsVal::array()
    for k, _ in config.words {
      hint.push(@js.JsVal::from_string(k))
    }
    @mode.register_helper("hintWords", "mllike", hint)
    @mode.Mode::new(
      "mllike",
      _ => {
        let state : State = { config, context: Base, }
        state
      },
      block_comment_start="(*",
      block_comment_end="*)",
      line_comment?=if config.slash_comments { Some("//") } else { None },
    )
  })
  for (mime, spec) in standard_specs() {
    @mode.define_mime(mime, @mode.ModeSpec::from_json(spec))
  }
}

///|
fn init {
  register()
}
