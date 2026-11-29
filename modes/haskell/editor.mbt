///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, _ => 1)
  stream.pos = end
  self.style(stream.current(), style)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("haskell", (_, spec) => {
    let extra : Map[String, String] = Map([])
    if spec.get("overrideKeywords") is Some(Object(o)) {
      for k, v in o {
        if v is String(s) {
          extra[k] = s
        }
      }
    }
    let template = State::new(override_keywords=extra)
    @mode.Mode::new(
      "haskell",
      _ => { ..template, },
      block_comment_start="{-",
      block_comment_end="-}",
      line_comment="--",
    )
  })
  @mode.define_mime("text/x-haskell", @mode.ModeSpec::new("haskell"))
}

///|
fn init {
  register()
}
