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
    stream.sol(),
    Layout::new(column=() => stream.column(), indentation=() => {
      stream.indentation()
    }),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn blank_line(self) {
  self.state.blank_line()
  None
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  self.state.indent(after)
}

///|
/// A line that may move once it is typed: a bullet, a closing brace, `end`,
/// or the end of a proof.
fn is_electric_input(text : String) -> Bool {
  let start = @tokenizer.whitespace_end(text, 0)
  guard text.get(start) is Some(first) else { return false }
  if first is ('-' | '+' | '*') {
    return text[start:].iter().all(c => c.to_int() == first.to_int())
  }
  text[start:] is ("}" | "end" | "Qed." | "Defined." | "Admitted." | "Abort.")
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rocq", (config, _) => {
    @mode.Mode::new(
      "rocq",
      _ => Editor::{ state: State::new(indent_unit=config.indent_unit), },
      has_indent=true,
      electric_input=@mode.ElectricInput::of(
        "^\\s*(\\}|-+|\\++|\\*+|end|(Qed|Defined|Admitted|Abort)\\.)$", is_electric_input,
      ),
      block_comment_start="(*",
      block_comment_end="*)",
      props={
        "fold": Json::string("indent"),
        "closeBrackets": { "pairs": "()[]{}\"\"" },
      },
    )
  })
  for mime in ["text/x-rocq", "text/x-coq"] {
    @mode.define_mime(mime, @mode.ModeSpec::new("rocq"))
  }
}

///|
fn init {
  register()
}
