///|
impl @mode.ModeState for State with fn copy(self) {
  // CodeMirror copies the stack but shares the command plugins' argument counters.
  { stack: self.stack.copy(), phase: self.phase, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, stream.start)
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn blank_line(self) {
  self.blank()
  None
}

///|
pub fn stex_mode(
  _config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let math = spec.get_bool("inMathMode")
  @mode.Mode::new("stex", _ => State::new(in_math_mode=math), line_comment="%")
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
