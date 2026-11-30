///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, s) {
  let (end, style) = self.0.read_raw(
    s.string,
    s.start,
    s.pos,
    origin=s.line_start,
  )
  s.pos = end
  style
}

///|
pub fn register() -> Unit {
  @mode.define_mode("perl", (_, _) => {
    @mode.Mode::new(
      "perl",
      _ => EditorState(@shared.State::new()),
      line_comment="#",
    )
  })
  @mode.register_helper(
    "wordChars",
    "perl",
    @js.RegExp::new("[\\w$]").to_jsval(),
  )
  @mode.define_mime("text/x-perl", @mode.ModeSpec::new("perl"))
}

///|
fn init {
  register()
}
