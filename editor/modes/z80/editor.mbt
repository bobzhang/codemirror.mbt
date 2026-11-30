///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(
    stream.string,
    stream.pos,
    stream.sol(),
    stream.column() == 0,
    () => stream.indentation() != 0,
    end => @js.str_slice(stream.string, stream.start, end),
    _ => 1,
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
  @mode.Mode::new("z80", _ => {
    let state : State = { ez80, context: Initial, }
    state
  })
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
