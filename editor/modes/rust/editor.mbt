///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, pending: self.pending.copy(), indents: self.indents.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let (end, style) = self.read(stream.string, stream.pos, () => {
    stream.indentation()
  })
  stream.pos = end
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _) {
  self.indent(text_after)
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "state" =>
      Json::string(
        match self.phase {
          Code => "start"
          StringLiteral => "string"
          Raw => "string_raw"
          RawHash => "string_raw_hash"
          Comment => "comment"
        },
      )
    "stack" => Json::array([])
    "indent" => Json::array(self.indents.map(n => Json::number(n.to_double())))
    _ => Json::null()
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("rust", (config, _) => {
    @mode.Mode::new(
      "rust",
      _ => State::new(indent_unit=config.indent_unit),
      has_inner_mode=true,
      has_indent=true,
      electric_input=@js.RegExp::new("^\\s*\\}$"),
      line_comment="//",
      block_comment_start="/*",
      block_comment_end="*/",
      props={ "fold": "brace" },
    )
  })
  @mode.define_mime("text/x-rustsrc", @mode.ModeSpec::new("rust"))
  @mode.define_mime("text/rust", @mode.ModeSpec::new("rust"))
}

///|
fn init {
  register()
}
