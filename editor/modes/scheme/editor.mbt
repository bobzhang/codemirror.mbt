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
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
    () => stream.column(),
    () => stream.indentation(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, _, _) {
  Some(self.state.indentation())
}

///|
pub fn register() -> Unit {
  @mode.define_mode("scheme", (_, _) => {
    @mode.Mode::new(
      "scheme",
      _ => Editor::{ state: State::new(), },
      has_indent=true,
      line_comment=";;",
      props={
        "fold": Json::string("brace-paren"),
        "closeBrackets": { "pairs": "()[]{}\"\"" },
      },
    )
  })
  @mode.define_mime("text/x-scheme", @mode.ModeSpec::new("scheme"))
}

///|
fn init {
  register()
}
