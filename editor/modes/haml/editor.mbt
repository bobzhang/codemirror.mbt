///|
priv struct Editor {
  routing : @shared.Routing
  html : &@mode.ModeState
  ruby : &@mode.ModeState
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  let result : Editor = {
    routing: self.routing.copy_for_editor(),
    html: self.html.copy(),
    ruby: self.ruby.copy(),
  }
  result
}

///|
impl @mode.ModeState for Editor with fn token(self, s) {
  let read = (child : &@mode.ModeState, pos : Int32) => {
    s.pos = pos
    let style = child.token(s)
    (s.pos, style)
  }
  let (end, style) = self.routing.read(
    s.string,
    s.pos,
    s.sol(),
    () => s.indentation(),
    pos => read(self.html, pos),
    pos => read(self.ruby, pos),
    () => {
      match self.ruby.get("tokenize") {
        Array(a) => a.length() == 1
        _ => false
      }
    },
  )
  s.pos = end
  style
}

///|
pub fn haml_mode(
  config : @mode.ModeConfig,
  _spec : @mode.ModeSpec,
) -> @mode.Mode {
  let html = @mode.get_mode(config, @mode.ModeSpec::new("htmlmixed"))
  let ruby = @mode.get_mode(config, @mode.ModeSpec::new("ruby"))
  @mode.Mode::new("haml", _ => {
    let s : Editor = {
      routing: @shared.Routing::new(),
      html: @mode.start_state(html),
      ruby: @mode.start_state(ruby),
    }
    s
  })
}

///|
pub fn register() -> Unit {
  @mode.define_mode("haml", haml_mode)
  @mode.define_mime("text/x-haml", @mode.ModeSpec::new("haml"))
}

///|
fn init {
  register()
}
