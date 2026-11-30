///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy_for_editor(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, s) {
  let (end, style) = self.state.read_code_unit(
    s.string[:],
    s.pos,
    s.start,
    s.line_start,
    () => s.indentation(),
    (a, b) => @js.str_slice(s.string, a, b),
  )
  s.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, line) {
  self.state.indent(after, line~)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("stylus", (config, _) => {
    let new_state = @shared.editor_state_factory(config.indent_unit)
    @mode.Mode::new(
      "stylus",
      base => Editor::{ state: new_state(base), },
      has_indent=true,
      electric_chars="}",
      block_comment_start="/*",
      block_comment_end="*/",
      block_comment_continue=" * ",
      line_comment="//",
      props={ "fold": "indent" },
    )
  })
  let hint = @js.JsVal::array()
  for w in hint_words_list {
    hint.push(@js.JsVal::from_string(w))
  }
  @mode.register_helper("hintWords", "stylus", hint)
  @mode.define_mime("text/x-styl", @mode.ModeSpec::new("stylus"))
}

///|
fn init {
  register()
}
