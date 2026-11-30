///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
    () => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, _, _) {
  Some(self.indentation())
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "lastToken" =>
      match self.last_token {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
pub fn clojure_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  @mode.Mode::new(
    "clojure",
    _ => State::new(indent_unit=config.indent_unit),
    has_indent=true,
    line_comment=";;",
    props={
      "closeBrackets": { "pairs": "()[]{}\"\"" },
      "fold": Json::string("brace"),
    },
  )
}

///|
pub fn register() -> Unit {
  let hint = @js.JsVal::array()
  for list in [atoms, special_forms, core_symbols] {
    for w in list {
      hint.push(@js.JsVal::from_string(w))
    }
  }
  @mode.register_helper("hintWords", "clojure", hint)
  @mode.define_mode("clojure", clojure_mode)
  for mime in ["text/x-clojure", "text/x-clojurescript", "application/edn"] {
    @mode.define_mime(mime, @mode.ModeSpec::new("clojure"))
  }
}

///|
fn init {
  register()
}
