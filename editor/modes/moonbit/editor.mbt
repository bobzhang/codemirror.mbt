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
  let line = stream.string
  let (end, style) = self.state.read_token(line, stream.pos, stream.sol(), () => {
    // The layout only needs the leading whitespace and the hidden prefix.
    if stream.line_start < 0 || stream.line_start > line.length() {
      stream.indentation()
    } else {
      @tokenizer.Line::new(
        line,
        start=stream.line_start,
        tab_size=stream.tab_size,
      ).indentation()
    }
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  self.state.indent(after)
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  match key {
    "state" => Json::string(self.state.phase_name())
    "stack" => Json::array(self.state.phase_stack().map(Json::string).collect())
    "indent" =>
      Json::array(
        self.state
        .indent_levels()
        .map(n => Json::number(n.to_double()))
        .collect(),
      )
    _ => Json::null()
  }
}

///|
fn is_electric_input(text : String) -> Bool {
  let i = @tokenizer.whitespace_end(text, 0)
  i + 1 == text.length() && text.code_unit_at(i) is ('}' | ']' | ')')
}

///|
pub fn register() -> Unit {
  @mode.define_mode("moonbit", (config, _) => {
    @mode.Mode::new(
      "moonbit",
      _ => Editor::{ state: State::new(indent_unit=config.indent_unit), },
      has_indent=true,
      has_inner_mode=true,
      electric_input=@mode.ElectricInput::of(
        "^\\s*[\\}\\]\\)]$", is_electric_input,
      ),
      line_comment="//",
      props={
        "fold": Json::string("brace"),
        "closeBrackets": { "pairs": "()[]{}\"\"" },
      },
    )
  })
  @mode.define_mime("text/x-moonbit", @mode.ModeSpec::new("moonbit"))
}

///|
fn init {
  register()
}
