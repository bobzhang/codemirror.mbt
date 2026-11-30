///|
priv struct Editor {
  state : State
}

///|
impl @mode.ModeState for Editor with fn copy(self) {
  { state: self.state.copy(), }
}

///|
impl @mode.ModeState for Editor with fn token(self, stream) {
  let (end, style) = self.state.read_token(
    stream.string[:],
    stream.start,
    stream.pos,
    stream.line_start,
    () => stream.indentation(),
    (a, b) => @js.to_lower(@js.str_slice(stream.string, a, b)),
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for Editor with fn indent(self, _, _) {
  self.state.indentation()
}

///|
fn css_table(key : String) -> Map[String, Json] {
  if @mode.mime_spec("text/css") is Some(spec) &&
    spec.get(key) is Some(Object(entries)) {
    entries.copy()
  } else {
    Map([])
  }
}

///|
pub fn register() -> Unit {
  @mode.define_mode("sass", (config, _) => {
    let properties = css_table("propertyKeywords")
    // Registered MIME tables can contain arbitrary names. A sorted array
    // allows a prefix check without materializing each hyphenated prefix.
    let names = properties.keys().collect()
    names.sort_by(String::lexical_compare)
    let colors = css_table("colorKeywords")
    let values = css_table("valueKeywords")
    let font = css_table("fontProperties")
    let has = (group : @css_tables.KeywordGroup, word : String) => {
      match group {
        Property => properties.contains(word)
        PropertyPrefix => {
          let prefix = word + "-"
          let i = match
            names[:].binary_search_by(candidate => {
              candidate.lexical_compare(prefix)
            }) {
            Ok(i) | Err(i) => i
          }
          names.get(i) is Some(candidate) && candidate.has_prefix(prefix[:])
        }
        Color => colors.contains(word)
        Value => values.contains(word)
        FontProperty => font.contains(word)
      }
    }
    @mode.Mode::new(
      "sass",
      _ => Editor::{ state: State::with_tables(config.indent_unit, has), },
      has_indent=true,
      block_comment_start="/*",
      block_comment_end="*/",
      line_comment="//",
      props={ "fold": Json::string("indent") },
    )
  })
  @mode.define_mime("text/x-sass", @mode.ModeSpec::new("sass"))
}

///|
fn init {
  register()
}
