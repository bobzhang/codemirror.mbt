///|
priv struct Editor(@shared.Overlay)

///|
impl @mode.ModeState for Editor with fn copy(self) {
  Editor(self.0.copy_for_editor())
}

///|
impl @mode.ModeState for Editor with fn blank_line(self) {
  self.0.blank_line()
}

///|
impl @mode.ModeState for Editor with fn get(self, key) {
  self.0.property(key)
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.0.read_raw(
    stream.string[:],
    stream.pos,
    stream.start,
    stream.sol(),
  )
  stream.pos = end
  style
}

///|
pub fn gfm_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let options = @shared.markdown_options(spec.options)
  let markdown = @mode.get_mode(config, { name: "markdown", options, })
  let start = @shared.overlay_mode(!(spec.get("gitHubSpice") is Some(False)))
  let overlay = @mode.Mode::new("gfm-overlay", _ => Editor(start()))
  @mode.overlay_mode(markdown, overlay)
}

///|
pub fn register() -> Unit {
  @mode.define_mode("gfm", gfm_mode)
  @mode.define_mime("text/x-gfm", @mode.ModeSpec::new("gfm"))
}

///|
fn init {
  register()
}
