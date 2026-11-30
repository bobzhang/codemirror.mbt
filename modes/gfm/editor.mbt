///|
impl @mode.ModeState for GfmOverlay with fn copy(self) {
  { ..self, hostname: { val: None, }, combine_tokens: false, }
}

///|
impl @mode.ModeState for GfmOverlay with fn blank_line(self) {
  self.hostname.val = None
  self.code = false
  None
}

///|
impl @mode.ModeState for GfmOverlay with fn get(self, key) {
  match key {
    "combineTokens" =>
      if self.combine_tokens {
        Json::boolean(true)
      } else {
        Json::null()
      }
    "code" => Json::boolean(self.code)
    "codeBlock" => Json::boolean(self.code_block)
    "ateSpace" => Json::boolean(self.ate_space)
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for GfmOverlay with fn token(self, stream) {
  let (end, style) = self.read(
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
  let options = markdown_options(spec.options)
  let markdown = @mode.get_mode(config, { name: "markdown", options, })
  let conf : OverlayConf = {
    github_spice: !(spec.get("gitHubSpice") is Some(False)),
    code_depth: { val: 0, },
  }
  let overlay = @mode.Mode::new("gfm-overlay", _ => {
    (
      {
        conf,
        code: false,
        code_block: false,
        ate_space: false,
        hostname: { val: None, },
        combine_tokens: false,
      } : GfmOverlay)
  })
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
