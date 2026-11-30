///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_token(
    stream.string,
    stream.start,
    stream.pos,
    sol=stream.sol(),
    indentation=() => stream.indentation(),
    column=() => stream.column(),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _line) {
  self.0.indent_after(text_after[:], consume_switch_label=true)
}

///|
pub fn go_mode(config : @mode.ModeConfig, _spec : @mode.ModeSpec) -> @mode.Mode {
  @mode.Mode::new(
    "go",
    base => {
      EditorState(@shared.State::new(indent_unit=config.indent_unit, base~))
    },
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
