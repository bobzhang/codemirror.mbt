///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, indent_stack: self.indent_stack.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string,
    stream.pos,
    () => stream.indentation(),
    from => @tokenizer.whitespace_end(stream.string, from),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  Some(self.indent(text_after))
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "state" => Json::string(if self.comment { "comment" } else { "start" })
    "stack" => Json::array([])
    "indent" =>
      Json::array(self.indent_stack.map(n => Json::number(n.to_double())))
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("nsis", (config, _) => {
    @mode.Mode::new(
      "nsis",
      _ => State::new(indent_unit=config.indent_unit),
      has_indent=true,
      electric_input=@js.RegExp::new(
        "^\\s*((Function|PageEx|Section|Section(Group)?)End|(\\!(endif|macroend))|\\$\\{(End(If|Unless|While)|Loop(Until)|Next)\\})$",
        flags="i",
      ),
      line_comment="#;",
      block_comment_start="/*",
      block_comment_end="*/",
      has_inner_mode=true,
    )
  })
  @mode.define_mime("text/x-nsis", @mode.ModeSpec::new("nsis"))
}

///|
fn init {
  register()
}
