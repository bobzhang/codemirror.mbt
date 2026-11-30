///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, s) {
  let stream : Stream = {
    string: s.string[:],
    words: self.conf.words(s.string[:]),
    start: s.start,
    pos: s.pos,
    line_start: s.line_start,
    indent: () => s.indentation(),
    slice: (a, b) => @js.str_slice(s.string, a, b),
  }
  let style = self.read(stream)
  s.pos = stream.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, after, line) {
  self.indent(after, line~)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("stylus", (config, _) => {
    let conf : Conf = {
      indent_unit: config.indent_unit,
      override_style: None,
      recent: None,
    }
    @mode.Mode::new(
      "stylus",
      base => new_state(conf, base),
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
