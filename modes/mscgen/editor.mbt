// The upstream browser mode shares attribute-list membership across editors of
// the same dialect. A standalone document owns its list state.

///|
let mscgen_list : Ref[Bool] = { val: false, }

///|
let xu_list : Ref[Bool] = { val: false, }

///|
let msgenny_list : Ref[Bool] = { val: false, }

///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, _ => 1)
  stream.pos = end
  Some(style)
}

///|
pub fn mscgen_mode(
  _config : @mode.ModeConfig,
  spec : @mode.ModeSpec,
) -> @mode.Mode {
  let (dialect, attributes) = match spec.get_string("language") {
    Some("xu") => (Xu, xu_list)
    Some("msgenny") => (Msgenny, msgenny_list)
    _ => (Mscgen, mscgen_list)
  }
  @mode.Mode::new(
    "mscgen",
    _ => State::{ dialect, attributes, in_comment: false, in_string: false, },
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
