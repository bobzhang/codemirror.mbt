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
    start=stream.start,
    origin=stream.line_start,
    column=() => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, _, _) {
  Some(self.state.indent())
}

///|
pub fn register() -> Unit {
  @mode.define_mode("commonlisp", (config, _) => {
    @mode.Mode::new(
      "commonlisp",
      _ => Editor::{ state: State::new(indent_unit=config.indent_unit), },
      has_indent=true,
      line_comment=";;",
      block_comment_start="#|",
      block_comment_end="|#",
      props={
        "closeBrackets": { "pairs": "()[]{}\"\"" },
        "fold": Json::string("brace-paren"),
      },
    )
  })
  @mode.define_mime("text/x-common-lisp", @mode.ModeSpec::new("commonlisp"))
}

///|
fn init {
  register()
}
