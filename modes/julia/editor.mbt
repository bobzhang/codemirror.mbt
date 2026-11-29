///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, scopes: self.scopes.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cursor : Cursor = {
    line: stream.string,
    pos: stream.pos,
    lookahead: None,
    start: stream.start,
    line_start: stream.line_start,
    width: _ => 1,
  }
  let style = self.read(cursor)
  stream.pos = cursor.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, after, _) {
  Some(self.indentation(after))
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [keywords_list, builtins_list] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "julia", hint)
  @mode.define_mode("julia", (config, _) => {
    @mode.Mode::new(
      "julia",
      _ => State::new(indent_unit=config.indent_unit),
      has_indent=true,
      electric_input=@js.RegExp::new("\\b(end|else|catch|finally)\\b"),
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
