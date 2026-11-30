///|
priv struct Editor {
  visible_prefix : (@mode.StringStream, String, Int32) -> String
  state : State
  base_mode : @mode.Mode
  base : &@mode.ModeState
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { ..self, state: self.state.copy_for_editor(), base: self.base.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let full = stream.string
  let (end, style) = self.state.read_token(full, stream.pos, limit => {
    if limit < full.length() {
      stream.string = (self.visible_prefix)(stream, full, limit)
    }
    let style = self.base.token(stream)
    if limit < full.length() {
      stream.string = full
    }
    (stream.pos, style)
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn inner_mode(self) {
  if self.state.in_base() {
    Some((self.base_mode, self.base))
  } else {
    None
  }
}

///|
impl @mode.ModeState for Editor with fn indent(self, text, line) {
  if self.state.in_base() && self.base_mode.has_indent {
    self.base.indent(text, line)
  } else {
    None
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("smarty", (config, spec) => {
    let right = spec.get_string("rightDelimiter").unwrap_or("}")
    let left = spec.get_string("leftDelimiter").unwrap_or("{")
    let version = match spec.get_int("version") {
      Some(v) if v != 0 => v
      _ => 2
    }
    let base_mode = @mode.get_mode(
      config,
      match spec.get("baseMode") {
        Some(Null) | None => @mode.ModeSpec::new("null")
        Some(j) => @mode.ModeSpec::from_json(j)
      },
    )
    let template = State::new(
      left_delimiter=left,
      right_delimiter=right,
      version~,
    )
    let (open_comment, close_comment) = template.comment_delimiters()
    let visible_prefix = @mode.visible_prefix_cache()
    @mode.Mode::new(
      "smarty",
      _ => {
        let st : Editor = {
          visible_prefix,
          state: template.copy_for_editor(),
          base_mode,
          base: @mode.start_state(base_mode),
        }
        st
      },
      has_inner_mode=true,
      has_indent=true,
      block_comment_start=open_comment,
      block_comment_end=close_comment,
    )
  })
  @mode.define_mime("text/x-smarty", @mode.ModeSpec::new("smarty"))
}

///|
fn init {
  register()
}
