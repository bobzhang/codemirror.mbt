///|
using @mode {type StringStream}

///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  self.read_token(stream)
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  let indentation = self.indent_after(text_after)
  // CodeMirror 5 consumes the pending case when the editor indents a sibling label.
  if indentation is SwitchLabel(_) {
    self.context.type_ = "}"
  }
  indentation.columns()
}

///|
pub fn go_mode(config : @mode.ModeConfig, _spec : @mode.ModeSpec) -> @mode.Mode {
  @mode.Mode::new(
    "go",
    base => State::new(indent_unit=config.indent_unit, base~),
    has_indent=true,
    electric_chars="{}):",
    block_comment_start="/*",
    block_comment_end="*/",
    line_comment="//",
    props={
      "closeBrackets": Json::string("()[]{}''\"\"``"),
      "fold": Json::string("brace"),
    },
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("go", go_mode)
  @mode.define_mime("text/x-go", @mode.ModeSpec::new("go"))
}

///|
fn init {
  register()
}
