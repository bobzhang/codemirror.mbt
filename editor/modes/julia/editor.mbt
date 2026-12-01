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
  let (end, style) = self.state.read_token(
    stream.string,
    stream.pos,
    stream.start,
    stream.line_start,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  Some(self.state.indentation(after))
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for word in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(word))
  }
  @mode.register_helper("hintWords", "julia", hint)
  @mode.define_mode("julia", (config, _) => {
    @mode.Mode::new(
      "julia",
      _ => Editor::{ state: State::new(indent_unit=config.indent_unit), },
      has_indent=true,
      electric_input=@mode.ElectricInput::new("\\b(end|else|catch|finally)\\b"),
      block_comment_start="#=",
      block_comment_end="=#",
      line_comment="#",
      props={
        "closeBrackets": Json::string("()[]{}\"\""),
        "fold": Json::string("indent"),
      },
    )
  })
  @mode.define_mime("text/x-julia", @mode.ModeSpec::new("julia"))
}

///|
fn init {
  register()
}
