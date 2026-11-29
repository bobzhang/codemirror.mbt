///|
priv struct EditorOverlay {
  state : GfmOverlay
  mut hint_stream : @mode.StringStream?
}

///|
impl @mode.ModeState for EditorOverlay with fn copy(self) {
  {
    state: { ..self.state, host_end: 0, combine_tokens: false, },
    hint_stream: None,
  }
}

///|
impl @mode.ModeState for EditorOverlay with fn blank_line(self) {
  self.hint_stream = None
  self.state.host_end = 0
  self.state.code = false
  None
}

///|
impl @mode.ModeState for EditorOverlay with fn get(self, key) {
  match key {
    "combineTokens" =>
      if self.state.combine_tokens {
        Json::boolean(true)
      } else {
        Json::null()
      }
    "code" => Json::boolean(self.state.code)
    "codeBlock" => Json::boolean(self.state.code_block)
    "ateSpace" => Json::boolean(self.state.ate_space)
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for EditorOverlay with fn token(self, stream) {
  if !(self.hint_stream is Some(prev) && physical_equal(prev, stream)) {
    self.state.host_end = 0
  }
  let (end, style) = self.state.read(
    stream.string,
    stream.pos,
    stream.start,
    stream.sol(),
  )
  stream.pos = end
  self.hint_stream = if self.state.host_end > 0 && !stream.eol() {
    Some(stream)
  } else {
    None
  }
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
    let st : GfmOverlay = {
      conf,
      code: false,
      code_block: false,
      ate_space: false,
      host_next: -1,
      host_end: 0,
      combine_tokens: false,
    }
    ({ state: st, hint_stream: None, } : EditorOverlay)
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
