///|
priv struct EditorState(@shared.State)

///|
impl @mode.ModeState for EditorState with fn copy(self) {
  EditorState(self.0.copy_for_editor())
}

///|
impl @mode.ModeState for EditorState with fn token(self, stream) {
  let (end, style) = self.0.read_raw(
    stream.string,
    stream.start,
    stream.pos,
    indentation=() => stream.indentation(),
    lowercase=@mode.to_lower,
  )
  stream.pos = end
  style
}

///|
impl @mode.ModeState for EditorState with fn indent(self, text_after, _) {
  Some(self.0.indent(text_after))
}

///|
impl @mode.ModeState for EditorState with fn get(self, key) {
  self.0.get_property(key)
}

///|
fn dialect_of(spec : @mode.ModeSpec) -> Dialect {
  match spec.get_string("dialect") {
    Some("scss") => Scss
    Some("less") => Less
    Some("gss") => Gss
    _ => Css
  }
}

///|
/// Create a CSS mode. The `dialect` option selects "css" (default),
/// "scss", "less" or "gss"; `inline` starts in a declaration block.
pub fn css_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let dialect = dialect_of(spec)
  let line_comment = match dialect {
    Scss | Less => Some("//")
    _ => spec.get_string("lineComment")
  }
  let template = @shared.State::new(
    dialect~,
    inline=spec.get_bool("inline"),
    indent_unit=config.indent_unit,
    allow_nested=spec.get_bool("allowNested"),
    highlight_non_standard=!(config.extra.get(
        "highlightNonStandardPropertyKeywords",
      )
      is Some(False)),
  )
  @mode.Mode::new(
    "css",
    base => EditorState(template.fresh(base~)),
    has_indent=true,
    electric_chars="}",
    block_comment_start="/*",
    block_comment_end="*/",
    block_comment_continue=" * ",
    line_comment?,
    helper_type?=match dialect {
      Scss => Some("scss")
      Less => Some("less")
      Gss => Some("gss")
      Css => None
    },
    props={ "fold": Json::string("brace") },
  )
}

///|
fn key_set_json(words : Iter[String]) -> Json {
  let o : Map[String, Json] = Map([])
  for w in words {
    o[@mode.to_lower(w)] = Json::boolean(true)
  }
  Json::object(o)
}

///|
/// MIME spec options, including the keyword tables (as in the original,
/// other modes such as Sass read them from the MIME spec).
fn mime_options(dialect : String, keys : Array[String]) -> Map[String, Json] {
  let o : Map[String, Json] = { "dialect": Json::string(dialect) }
  if dialect != "css" {
    o["helperType"] = Json::string(dialect)
  }
  for k in keys {
    o[k] = key_set_json(@shared.mime_words(k))
  }
  o
}

///|
pub fn register() -> Unit {
  @mode.define_mode("css", css_mode)
  let common = [
    "mediaTypes", "mediaFeatures", "propertyKeywords", "nonStandardPropertyKeywords",
    "fontProperties", "colorKeywords", "valueKeywords",
  ]
  @mode.define_mime(
    "text/css",
    @mode.ModeSpec::new(
      "css",
      options=mime_options(
        "css",
        [..common, "documentTypes", "mediaValueKeywords", "counterDescriptors"],
      ),
    ),
  )
  @mode.define_mime(
    "text/x-scss",
    @mode.ModeSpec::new(
      "css",
      options=mime_options("scss", [..common, "mediaValueKeywords"]),
    ),
  )
  @mode.define_mime(
    "text/x-less",
    @mode.ModeSpec::new(
      "css",
      options=mime_options("less", [..common, "mediaValueKeywords"]),
    ),
  )
  @mode.define_mime(
    "text/x-gss",
    @mode.ModeSpec::new(
      "css",
      options=mime_options(
        "gss",
        [..common, "documentTypes", "counterDescriptors"],
      ),
    ),
  )
}

///|
fn init {
  register()
}
