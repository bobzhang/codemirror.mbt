///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy_for_editor(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_code_unit(
    stream.string,
    stream.pos,
    stream.start,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn blank_line(self) {
  self.state.blank()
  None
}

///|
pub fn stex_mode(
  _config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let math = spec.get_bool("inMathMode")
  @mode.Mode::new(
    "stex",
    _ => Editor::{ state: State::new(in_math_mode=math), },
    line_comment="%",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("stex", stex_mode)
  @mode.define_mime("text/x-stex", @mode.ModeSpec::new("stex"))
  @mode.define_mime("text/x-latex", @mode.ModeSpec::new("stex"))
}

///|
fn init {
  register()
}
