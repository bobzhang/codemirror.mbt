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
  let (end, style) = self.state.read_code_unit(stream.string, stream.pos, () => {
    stream.indentation()
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, text_after, _) {
  self.state.indent(text_after)
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  match key {
    "state" => Json::string(self.state.phase_name())
    "stack" => Json::array([])
    "indent" =>
      Json::array(
        self.state
        .indent_stack()
        .map(n => Json::number(n.to_double()))
        .collect(),
      )
    _ => Json::null()
  }
}

///|
fn is_electric_input(text : String) -> Bool {
  let i = @tokenizer.whitespace_end(text, 0)
  i + 1 == text.length() && text.code_unit_at(i) == '}'
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rust", (config, _) => {
    @mode.Mode::new(
      "rust",
      _ => Editor::{ state: State::new(indent_unit=config.indent_unit), },
      has_inner_mode=true,
      has_indent=true,
      electric_input=@mode.ElectricInput::of("^\\s*\\}$", is_electric_input),
      line_comment="//",
      block_comment_start="/*",
      block_comment_end="*/",
      props={ "fold": "brace" },
    )
  })
  @mode.define_mime("text/x-rustsrc", @mode.ModeSpec::new("rust"))
  @mode.define_mime("text/rust", @mode.ModeSpec::new("rust"))
}

///|
fn init {
  register()
}
