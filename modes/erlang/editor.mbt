///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, token_stack: self.token_stack.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cursor : Cursor = {
    line: stream.string,
    pos: stream.pos,
    start: stream.start,
    indentation: () => stream.indentation(),
    column: () => stream.column(),
  }
  let style = tokenizer(cursor, self)
  stream.pos = cursor.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  self.indent_hint(text_after)
}

///|
pub fn register() -> Unit {
  @mode.define_mime("text/x-erlang", @mode.ModeSpec::new("erlang"))
  @mode.define_mode("erlang", (config, _) => {
    @mode.Mode::new(
      "erlang",
      _ => State::new(indent_unit=config.indent_unit),
      has_indent=true,
      line_comment="%",
    )
  })
}

///|
fn init {
  register()
}
