///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, scopes: self.scopes.copy(), }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  let cursor : Cursor = {
    line: stream.string,
    start: stream.start,
    pos: stream.pos,
    line_start: stream.line_start,
    trailing_start: None,
    indentation: () => stream.indentation(),
    lower: (line, a, b) => @js.to_lower(@js.str_slice(line, a, b)),
  }
  let style = self.read(cursor)
  stream.pos = cursor.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, _, _) {
  self.scopes.last()
}

///|
fn css_table(key : String) -> Map[String, Unit] {
  let m = Map([])
  match @mode.mime_spec("text/css") {
    Some(spec) =>
      match spec.get(key) {
        Some(Object(o)) =>
          for k, _ in o {
            m[k] = ()
          }
        _ => ()
      }
    None => ()
  }
  m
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
    let has = (group : @css.KeywordGroup, word : String) => {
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
      _ => with_tables(config.indent_unit, has),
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
