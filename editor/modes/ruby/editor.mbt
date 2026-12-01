///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy_for_editor())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_raw(
    stream.string,
    stream.start,
    stream.pos,
    line_start=stream.line_start,
    indentation=() => stream.indentation(),
    column=() => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _line) {
  self.0.indent(text_after)
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  self.0.get_property(key)
}

///|
pub fn ruby_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "ruby",
    _ => EditorState(@shared.State::new(indent_unit=config.indent_unit)),
    has_indent=true,
    electric_input=@mode.ElectricInput::new(
      "^\\s*(?:end|rescue|elsif|else|\\})$",
    ),
    line_comment="#",
    props={ "fold": Json::string("indent") },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("ruby", ruby_mode)
  @mode.define_mime("text/x-ruby", @mode.ModeSpec::new("ruby"))
  let hint = @js.JsVal::array()
  for w in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "ruby", hint)
}

///|
fn init {
  register()
}
