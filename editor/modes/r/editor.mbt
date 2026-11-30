///|
priv struct Editor {
  state : State
  indent_unit : Int32
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, state: self.state.copy_for_editor(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
    () => stream.indentation(),
    () => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _) {
  self.state.indent_for_editor(text_after, self.indent_unit)
}

///|
pub fn register() -> Unit {
  @mode.register_helper("wordChars", "r", @js.RegExp::new("[\\w.]").to_jsval())
  let hint = @js.JsVal::array()
  for w in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "r", hint)
  @mode.define_mode("r", (config, _) => {
    let start = @shared.editor_state_factory(config.indent_unit)
    @mode.Mode::new(
      "r",
      _ => Editor::{ state: start(), indent_unit: config.indent_unit, },
      has_indent=true,
      line_comment="#",
    )
  })
  @mode.define_mime("text/x-rsrc", @mode.ModeSpec::new("r"))
}

///|
fn init {
  register()
}
