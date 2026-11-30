///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, after, _) {
  Some(self.indentation(after))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("oz", (config, _) => {
    let all_closings = middle.copy()
    all_closings.push("end")
    @mode.Mode::new(
      "oz",
      _ => State::new(indent_unit=config.indent_unit),
      has_indent=true,
      electric_input=@js.RegExp::new(
        "[\\[\\]]|(" + all_closings.join("|") + ")$",
      ),
      line_comment="%",
      block_comment_start="/*",
      block_comment_end="*/",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-oz", @mode.ModeSpec::new("oz"))
}

///|
fn init {
  register()
}
