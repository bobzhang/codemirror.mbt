///|
fn Phase::name(self : Phase) -> String {
  match self {
    Code => "start"
    Quoted => "string"
    LineString => "line_string"
    Interpolation => "interp"
    Brace => "brace"
  }
}

///|
impl @mode.ModeState for State with fn copy(self) {
  {
    ..self,
    stack: self.stack.copy(),
    indents: self.indents.copy(),
    pending: self.pending.copy(),
  }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let line = stream.string
  let (end, style) = self.read(
    line,
    stream.pos,
    stream.sol(),
    () => {
      // The layout only needs the leading whitespace and the hidden prefix.
      if stream.line_start < 0 || stream.line_start > line.length() {
        stream.indentation()
      } else {
        @tokenizer.Line::new(
          line,
          start=stream.line_start,
          tab_size=stream.tab_size,
        ).indentation()
      }
    },
    open => generic_tail(line, open),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, after, _) {
  self.indent(after)
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "state" => Json::string(self.phase.name())
    "stack" => Json::array(self.stack.map(p => Json::string(p.name())))
    "indent" => Json::array(self.indents.map(n => Json::number(n.to_double())))
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("moonbit", (config, _) => {
    @mode.Mode::new(
      "moonbit",
      _ => State::new(indent_unit=config.indent_unit),
      has_indent=true,
      has_inner_mode=true,
      electric_input=@js.RegExp::new("^\\s*[\\}\\]\\)]$"),
      line_comment="//",
      props={
        "fold": Json::string("brace"),
        "closeBrackets": { "pairs": "()[]{}\"\"" },
      },
    )
  })
  @mode.define_mime("text/x-moonbit", @mode.ModeSpec::new("moonbit"))
}

///|
fn init {
  register()
}
