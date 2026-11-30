///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_raw(stream.string, stream.start, stream.pos)
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _line) {
  Some(self.0.indent(text_after))
}

///|
pub fn lua_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let is_special = match spec.get("specials") {
    Some(Array(a)) => {
      let patterns = a.filter_map(x => {
        if x is String(s) {
          Some(s)
        } else {
          None
        }
      })
      let re = @js.RegExp::new("^(?:" + patterns.join("|") + ")$", flags="i")
      word => re.matches(word)
    }
    _ => word => word.is_empty()
  }
  @mode.Mode::new(
    "lua",
    base => {
      EditorState(
        @shared.State::new(indent_unit=config.indent_unit, base~, is_special~),
      )
    },
    has_indent=true,
    electric_input=@js.RegExp::new("^\\s*(?:end|until|else|\\)|\\})$"),
    line_comment="--",
    block_comment_start="--[[",
    block_comment_end="]]",
  )
}

///|
pub fn register() -> Unit {
  @mode.define_mode("lua", lua_mode)
  @mode.define_mime("text/x-lua", @mode.ModeSpec::new("lua"))
}

///|
fn init {
  register()
}
