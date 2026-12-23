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
  let (end, style) = self.state.read_token(stream.string, stream.pos, () => {
    stream.indentation()
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  self.state.indent(after)
}

///|
fn is_electric_input(text : String) -> Bool {
  let i = @tokenizer.whitespace_end(text, 0)
  i + 1 == text.length() && text[i] is ('}' | ']' | ')')
}

///|
pub fn register() -> Unit {
  @mode.define_mode("jasmin", (config, _) => {
    @mode.Mode::new(
      "jasmin",
      _ => Editor::{ state: State::new(indent_unit=config.indent_unit), },
      has_indent=true,
      electric_input=@mode.ElectricInput::of(
        "^\\s*[\\}\\]\\)]$", is_electric_input,
      ),
      line_comment="//",
      block_comment_start="/*",
      block_comment_end="*/",
      block_comment_continue=" * ",
      props={
        "fold": Json::string("brace"),
        "closeBrackets": { "pairs": "()[]{}\"\"" },
      },
    )
  })
  @mode.define_mime("text/x-jasmin", @mode.ModeSpec::new("jasmin"))
}

///|
fn init {
  register()
}
