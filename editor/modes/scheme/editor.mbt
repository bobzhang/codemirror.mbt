///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
    () => stream.column(),
    () => stream.indentation(),
    _ => 1,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, _, _) {
  Some(self.indentation())
}

///|
pub fn register() -> Unit {
  @mode.define_mode("scheme", (_, _) => {
    @mode.Mode::new(
      "scheme",
      _ => State::new(),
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
