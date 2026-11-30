///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_token(stream.string, stream.start, stream.pos)
  stream.pos = end
  style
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
    let template = @shared.State::new(override_keywords=extra)
    @mode.Mode::new(
      "haskell",
      _ => EditorState(template.copy()),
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
