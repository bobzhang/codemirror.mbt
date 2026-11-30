///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy_for_editor())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_token(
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
impl @mode.ModeState for EditorState with fn indent(self, _, _) {
  Some(self.0.indentation())
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  match key {
    "lastToken" =>
      match self.0.last_token() {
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
    _ => EditorState(@shared.State::new(indent_unit=config.indent_unit)),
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
  for word in @shared.hint_words() {
    hint.push(@js.JsVal::from_string(word))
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
