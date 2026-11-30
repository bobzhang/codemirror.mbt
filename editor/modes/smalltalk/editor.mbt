///|
priv struct EditorState {
  tokens : State
  indent_unit : Int32
  mut user_indent_delta : Double
}

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  { ..self, tokens: { ..self.tokens, }, }
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let indentation = stream.indentation()
  self.user_indent_delta = if indentation > 0 {
    indentation.to_double() / self.indent_unit.to_double() -
    self.tokens.bracket_depth.to_double()
  } else {
    0.0
  }
  let (end, style) = self.tokens.read_token(
    stream.string,
    stream.pos,
    stream.start,
    _ => 1,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn blank_line(self) {
  self.user_indent_delta = 0
  None
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _line) {
  let delta = if self.tokens.phase is Main && text_after.get(0) == Some(']') {
    -1.0
  } else {
    self.user_indent_delta
  }
  Some(
    ((self.tokens.bracket_depth.to_double() + delta) *
    self.indent_unit.to_double())
    .round()
    .to_int(),
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("smalltalk", (config, _) => {
    @mode.Mode::new(
      "smalltalk",
      _ => {
        let editor : EditorState = {
          tokens: State::new(),
          indent_unit: config.indent_unit,
          user_indent_delta: 0,
        }
        editor
      },
      has_indent=true,
      electric_chars="]",
    )
  })
  @mode.define_mime("text/x-stsrc", @mode.ModeSpec::new("smalltalk"))
}

///|
fn init {
  register()
}
