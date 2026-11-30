///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
// Input lookahead belongs to its stream, and never to a copied lexical state.
extern "js" fn stream_cache(
  make : () -> Ref[@basic.Cursor?],
) -> (@mode.StringStream) -> Ref[@basic.Cursor?] =
  #|make => {
  #|  const entries = new WeakMap()
  #|  return stream => {
  #|    let slot = entries.get(stream)
  #|    if (!slot) entries.set(stream, slot = make())
  #|    return slot
  #|  }
  #|}

///|
let cache_for : (@mode.StringStream) -> Ref[@basic.Cursor?] = stream_cache(() => {
  val: None,
})

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let slot = cache_for(stream)
  let c = match slot.val {
    Some(old) =>
      old.resume_numeric(stream.string, pos=stream.pos, start=stream.start)
    None =>
      @basic.Cursor::new(stream.string, pos=stream.pos, start=stream.start)
  }
  let k = self.0.read(c, stream.sol())
  slot.val = if c.has_numeric_lookahead() { Some(c) } else { None }
  stream.pos = c.pos
  k
}

///|
impl @mode.ModeState for EditorState with fn indent(self, after, _) {
  Some(self.0.indent(after))
}

///|
pub fn register() -> Unit {
  @mode.define_mode("vbscript", (config, spec) => {
    let is_asp = config.extra.get("isASP") is Some(True)
    let indent_unit = config.indent_unit
    let single_line_string_errors = spec.get_bool("singleLineStringErrors")
    @mode.Mode::new(
      "vbscript",
      _ => {
        EditorState(
          @shared.State::new(indent_unit~, is_asp~, single_line_string_errors~),
        )
      },
      has_indent=true,
      electric_chars="dDpPtTfFeE ",
    )
  })
  @mode.define_mime("text/vbscript", @mode.ModeSpec::new("vbscript"))
}

///|
fn init {
  register()
}
