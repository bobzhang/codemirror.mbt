///|
priv struct EditorState {
  scanner : State
  mut indentation : Int32
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { ..self, scanner: { ..self.scanner, }, }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  if stream.sol() {
    self.indentation = 6
  }
  let (end, style) = self.scanner.read_token(
    stream.string,
    stream.pos,
    stream.start,
    () => stream.column(),
    _ => 1,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, _text_after, _line) {
  Some(self.indentation)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("cobol", (_, _) => {
    @mode.Mode::new(
      "cobol",
      _ => EditorState::{ scanner: State::new(), indentation: 0, },
      has_indent=true,
    )
  })
  @mode.define_mime("text/x-cobol", @mode.ModeSpec::new("cobol"))
}

///|
fn init {
  register()
}
