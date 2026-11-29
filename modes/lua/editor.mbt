///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read_token(stream.string, stream.pos, _ => 1, end => {
    @js.str_slice(stream.string, stream.start, end)
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _line) {
  Some(self.indent(text_after))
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
    base => State::new(indent_unit=config.indent_unit, base~, is_special~),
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
