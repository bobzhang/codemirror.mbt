///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, editor) {
  let stream : Stream = {
    line: editor.string,
    pos: editor.pos,
    start: editor.start,
    width: _ => 1,
    slice: (start, end) => @js.str_slice(editor.string, start, end),
    closing_delimiter: (needle, from) => {
      @tokenizer.closing_delimiter(editor.string, needle, from)
    },
    find_literal: (needle, from) => {
      editor.string
      .unsafe_view(start=from, end=editor.string.length())
      .find(needle[:])
      .map(i => from + i)
    },
    lowercase: @js.to_lower,
    indentation: () => editor.indentation(),
  }
  let style = self.read(stream)
  editor.pos = stream.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, _) {
  Some(self.indent(text_after))
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "state" => Json::string(self.state)
    "context" => context_json(self.context)
    "stateArg" =>
      match self.state_arg {
        Some(s) => Json::string(s)
        None => Json::null()
      }
    _ => Json::null()
  }
}

///|
fn context_json(c : Context) -> Json {
  {
    "type": Json::string(c.ty),
    "indent": Json::number(c.indent.to_double()),
    "prev": match c.prev {
      Some(p) => context_json(p)
      None => Json::null()
    },
  }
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
  let conf = configuration(
    dialect,
    spec.get_bool("inline"),
    config.indent_unit,
    spec.get_bool("allowNested"),
    !(config.extra.get("highlightNonStandardPropertyKeywords") is Some(False)),
  )
  @mode.Mode::new(
    "css",
    base => State::from_config(conf, base),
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
fn key_set_json(words : Array[String]) -> Json {
  let o : Map[String, Json] = Map([])
  for w in words {
    o[@js.to_lower(w)] = Json::boolean(true)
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
    o[k] = match k {
      "documentTypes" => key_set_json(document_types_list)
      "mediaTypes" => key_set_json(media_types_list)
      "mediaFeatures" => key_set_json(media_features_list)
      "mediaValueKeywords" => key_set_json(media_value_keywords_list)
      "propertyKeywords" => key_set_json(property_keywords_list)
      "nonStandardPropertyKeywords" =>
        key_set_json(non_standard_property_keywords_list)
      "fontProperties" => key_set_json(font_properties_list)
      "counterDescriptors" => key_set_json(counter_descriptors_list)
      "colorKeywords" => key_set_json(color_keywords_list)
      _ => key_set_json(value_keywords_list)
    }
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
