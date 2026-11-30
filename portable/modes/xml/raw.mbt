///|
/// Copy an editor state. The mode and its copies share the last token type.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
/// Read one raw UTF-16 token with host layout measurements.
/// Tag names replace unmatched boundary units with U+FFFD. An editor can
/// supply its own slice operation to retain its native string semantics.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  sol~ : Bool,
  indentation~ : () -> Int32,
  column~ : () -> Int32,
  slice~ : (String, Int32, Int32) -> String = (text, from, to) => {
    @lexer.token_text(text[:], from, to)
  },
) -> (Int32, String?) {
  if self.tag_name is None && sol {
    self.indented = indentation()
  }
  let input : Cursor = {
    token_text: (from, to) => slice(line, from, to),
    line,
    trailing_slashes_end: 0,
    text_stop: None,
    start,
    pos,
    column,
  }
  let style = self.read_token(input)
  (input.pos, style)
}

///|
/// Read a CodeMirror state property for consumers of the mode.
pub fn State::get_property(self : State, key : String) -> Json {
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
      self.skip_attribute()
      Json::null()
    }
    "inText" => Json::boolean(self.tokenize is InText)
    "inTag" => Json::boolean(self.tokenize is InTag)
    "inAttribute" => Json::boolean(self.tokenize is InAttribute(_))
    _ => Json::null()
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
/// Update the tag name, tag start or indentation supplied by a host mode.
pub fn State::set_property(self : State, key : String, v : Json) -> Unit {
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
/// Start an editor state sharing this mode’s configuration and last token type.
/// Use State::new for an independent XML document.
pub fn State::start_for_editor(self : State, base_indent~ : Int32 = 0) -> State {
  start_state(self.conf, base_indent)
}
