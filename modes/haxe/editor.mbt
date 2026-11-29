///|
/// Converts a `{name, next}` linked list given in the mode options.
fn vars_of_json(j : Json?) -> Var? {
  match j {
    Some(Object(o)) =>
      Some({
        name: match o.get("name") {
          Some(String(s)) => s
          _ => "undefined"
        },
        next: vars_of_json(o.get("next")),
      })
    _ => None
  }
}

///|
pub fn register_modes() -> Unit {
  @mode.define_mode("haxe", (config, spec) => {
    let local_vars = vars_of_json(spec.get("localVars"))
    let global_vars = vars_of_json(spec.get("globalVars"))
    @mode.Mode::new(
      "haxe",
      basecolumn => {
        initial(basecolumn, config.indent_unit, local_vars, global_vars)
      },
      has_indent=true,
      electric_chars="{}",
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
    )
  })
  @mode.define_mime("text/x-haxe", @mode.ModeSpec::new("haxe"))
  @mode.define_mode("hxml", (_, _) => {
    @mode.Mode::new("hxml", _ => HxmlState::new(), line_comment="#")
  })
  @mode.define_mime("text/x-hxml", @mode.ModeSpec::new("hxml"))
}

///|
fn init {
  register_modes()
}

///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, cc: self.cc.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let c : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
  }
  let k = self.read(c, stream.sol(), () => stream.indentation(), () => {
    stream.column()
  })
  stream.pos = c.pos
  k
}

///|
impl @mode.ModeState for State with fn indent(self, after, _) {
  Some(self.indent(after))
}

///|
impl @mode.ModeState for HxmlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for HxmlState with fn token(self, stream) {
  let c : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
  }
  let k = self.read(c, stream.sol())
  stream.pos = c.pos
  k
}
