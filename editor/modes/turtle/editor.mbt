///|
priv struct Editor {
  lex : @shared.State
  layout : @rdf.Layout
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { lex: self.lex.copy(), layout: self.layout.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  self.layout.token(stream, self.lex.outside_literal(), (line, pos, start) => {
    self.lex.read_raw(line, start, pos)
  })
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  Some(self.layout.indent(after))
}

///|
pub fn turtle_mode(config : @mode.ModeConfig, _ : @mode.ModeSpec) -> @mode.Mode {
  let root = @rdf.Layout::new(config.indent_unit, close_parent_pattern=false)
  @mode.Mode::new(
    "turtle",
    _ => {
      let st : Editor = { lex: @shared.State::new(), layout: root.copy(), }
      st
    },
    has_indent=true,
    line_comment="#",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("turtle", turtle_mode)
  @mode.define_mime("text/turtle", @mode.ModeSpec::new("turtle"))
}

///|
fn init {
  register()
}
