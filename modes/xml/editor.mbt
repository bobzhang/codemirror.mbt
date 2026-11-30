///|
impl @mode.ModeState for State with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for State with fn token(self, stream) {
  if self.tag_name is None && stream.sol() {
    self.indented = stream.indentation()
  }
  let input : Cursor = {
    physical: stream.string[:],
    line: stream.string,
    trailing_slashes_end: 0,
    start: stream.start,
    pos: stream.pos,
    column: () => stream.column(),
  }
  let style = self.read_token(input)
  stream.pos = input.pos
  style
}

///|
impl @mode.ModeState for State with fn indent(self, text_after, full_line) {
  self.indent(text_after, full_line~)
}

///|
impl @mode.ModeState for State with fn get(self, key) {
  match key {
    "tagName" =>
      match self.tag_name {
        Some(t) => Json::string(t)
        None => Json::null()
      }
    "tagStart" =>
      match self.tag_start {
        Some(t) => Json::number(t.to_double())
        None => Json::null()
      }
    "type" =>
      match self.conf.ty {
        Some(t) => Json::string(t)
        None => Json::null()
      }
    "indented" => Json::number(self.indented.to_double())
    // The open tags, outermost first (xmlCurrentContext).
    "contextTags" => {
      let tags = []
      let mut cx = self.context
      while cx is Some(c) {
        tags.push(Json::string(c.tag_name))
        cx = c.prev
      }
      tags.rev_in_place()
      Json::array(tags)
    }
    "context" =>
      match self.context {
        Some(c) => context_json(c)
        None => Json::null()
      }
    // Mimics the tokenizer function properties inspected by other modes.
    "tokenize" =>
      {
        "isInText": Json::boolean(self.tokenize is InText),
        "isInAttribute": Json::boolean(self.tokenize is InAttribute(_)),
      }
    // Side-effecting accessor backing the mode's `skipAttribute` helper.
    "skipAttribute" => {
      if self.state is AttrValue {
        self.state = Attr
      }
      Json::null()
    }
    "inText" => Json::boolean(self.tokenize is InText)
    "inTag" => Json::boolean(self.tokenize is InTag)
    "inAttribute" => Json::boolean(self.tokenize is InAttribute(_))
    _ => Json::null()
  }
}

///|
impl @mode.ModeState for State with fn set(self, key, v) {
  match key {
    "tagName" =>
      self.tag_name = match v {
        String(s) => Some(s)
        _ => None
      }
    "tagStart" =>
      self.tag_start = match v {
        Number(n, ..) => Some(n.to_int())
        _ => None
      }
    "indented" =>
      match v {
        Number(n, ..) => self.indented = n.to_int()
        _ => ()
      }
    _ => ()
  }
}

///|
fn context_json(c : Context) -> Json {
  {
    "tagName": Json::string(c.tag_name),
    "indent": Json::number(c.indent.to_double()),
    "startOfLine": Json::boolean(c.start_of_line),
    "prev": match c.prev {
      Some(p) => context_json(p)
      None => Json::null()
    },
  }
}

///|
/// Create an XML (or HTML, with `htmlMode`) mode.
pub fn xml_mode(config : @mode.ModeConfig, spec : @mode.ModeSpec) -> @mode.Mode {
  let conf = make_config(config.indent_unit, spec.options)
  let html = spec.get_bool("htmlMode")
  let m = @mode.Mode::new(
    "xml",
    base => start_state(conf, base),
    has_indent=true,
    electric_input=@js.RegExp::new("<\\/[\\s\\w:]+>$"),
    block_comment_start="<!--",
    block_comment_end="-->",
    helper_type=if html { "html" } else { "xml" },
    props={ "configuration": Json::string(if html { "html" } else { "xml" }) },
  )
  m.funcs["xmlCurrentTag"] = st => {
    match st.get("tagName") {
      String(name) =>
        { "name": Json::string(name), "close": Json::boolean(false) }
      _ => Json::null()
    }
  }
  m.funcs["xmlCurrentContext"] = st => st.get("contextTags")
  m.funcs["skipAttribute"] = st => st.get("skipAttribute")
  m
}

///|
pub fn register() -> Unit {
  @mode.define_mode("xml", xml_mode)
  @mode.define_mime("text/xml", @mode.ModeSpec::new("xml"))
  @mode.define_mime("application/xml", @mode.ModeSpec::new("xml"))
  if @mode.mime_spec("text/html") is None {
    @mode.define_mime(
      "text/html",
      @mode.ModeSpec::new("xml", options={ "htmlMode": Json::boolean(true) }),
    )
  }
}

///|
fn init {
  register()
}
