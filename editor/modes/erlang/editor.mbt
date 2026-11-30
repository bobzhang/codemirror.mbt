///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_token(
    stream.string,
    stream.start,
    stream.pos,
    indentation=() => stream.indentation(),
    column=() => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _line) {
  self.0.indent_hint(text_after)
}

///|
pub fn register() -> Unit {
  @mode.define_mime("text/x-erlang", @mode.ModeSpec::new("erlang"))
  @mode.define_mode("erlang", (config, _) => {
    @mode.Mode::new(
      "erlang",
      _ => EditorState(@shared.State::new(indent_unit=config.indent_unit)),
      has_indent=true,
      line_comment="%",
    )
  })
}

///|
fn init {
  register()
}
