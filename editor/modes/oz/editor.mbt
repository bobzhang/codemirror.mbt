///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_token(stream.string, stream.pos)
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, after, _) {
  Some(self.state.indentation(after))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("oz", (config, _) => {
    let all_closings = @shared.closing_keywords()
    @mode.Mode::new(
      "oz",
      _ => Editor::{ state: State::new(indent_unit=config.indent_unit), },
      has_indent=true,
      electric_input=@mode.ElectricInput::new(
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
