///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cursor : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
    origin: stream.line_start,
    column: () => stream.column(),
  }
  let style = self.read(cursor)
  stream.pos = cursor.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, _, _) {
  Some(self.indent())
}

///|
pub fn register() -> Unit {
  @mode.define_mode("commonlisp", (config, _) => {
    @mode.Mode::new(
      "commonlisp",
      _ => State::new(indent_unit=config.indent_unit),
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
