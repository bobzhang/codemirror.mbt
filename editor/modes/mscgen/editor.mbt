///|
priv struct Editor {
  state : State
}

// The upstream browser mode shares attribute-list membership across editors of
// the same dialect. A standalone document owns its list state.

///|
let mscgen_template : State = State::new(dialect=Dialect::Mscgen)

///|
let xu_template : State = State::new(dialect=Dialect::Xu)

///|
let msgenny_template : State = State::new(dialect=Dialect::Msgenny)

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy_for_editor(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_token(stream.string, stream.pos)
  stream.pos = end
  Some(style)
}

///|
pub fn mscgen_mode(
  _config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let template = match spec.get_string("language") {
    Some("xu") => xu_template
    Some("msgenny") => msgenny_template
    _ => mscgen_template
  }
  @mode.Mode::new(
    "mscgen",
    _ => Editor::{ state: template.copy_for_editor(), },
    line_comment="#",
    block_comment_start="/*",
    block_comment_end="*/",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("mscgen", mscgen_mode)
  @mode.define_mime("text/x-mscgen", @mode.ModeSpec::new("mscgen"))
  @mode.define_mime("text/x-xu", {
    name: "mscgen",
    options: { "language": Json::string("xu") },
  })
  @mode.define_mime("text/x-msgenny", {
    name: "mscgen",
    options: { "language": Json::string("msgenny") },
  })
}

///|
fn init {
  register()
}
