///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_raw(
    stream.string,
    stream.start,
    stream.pos,
    sol=stream.sol(),
    first_column=stream.column() == 0,
    indented=() => stream.indentation() != 0,
  )
  stream.pos = end
  style
}

///|
pub fn z80_mode(
  _config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let ez80 = spec.get_bool("ez80")
  @mode.Mode::new("z80", _ => EditorState(@shared.State::new(ez80~)))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("z80", z80_mode)
  @mode.define_mime("text/x-z80", @mode.ModeSpec::new("z80"))
  @mode.define_mime("text/x-ez80", {
    name: "z80",
    options: { "ez80": Json::boolean(true) },
  })
}

///|
fn init {
  register()
}
