///|
priv struct Editor {
  lex : State
  layout : @rdf.Layout
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { lex: { ..self.lex, }, layout: self.layout.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  self.layout.token(stream, self.lex.quote is None, (line, pos, start) => {
    self.lex.read(line, pos, start, None)
  })
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  Some(self.layout.indent(after))
}

///|
fn sparql_mode(config : @mode.ModeConfig, _ : @mode.ModeSpec) -> @mode.Mode {
  let root = @rdf.Layout::new(config.indent_unit, close_parent_pattern=true)
  @mode.Mode::new(
    "sparql",
    _ => {
      let st : Editor = { lex: State::new(), layout: root.copy(), }
      st
    },
    has_indent=true,
    line_comment="#",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sparql", sparql_mode)
  @mode.define_mime("application/sparql-query", @mode.ModeSpec::new("sparql"))
}

///|
fn init {
  register()
}
