// XML / HTML mode (port of mode/xml/xml.js).

///|
priv struct XmlConfig {
  auto_self_closers : Array[String]
  implicitly_closed : Array[String]
  context_grabbers : Map[String, Array[String]]
  do_not_indent : Array[String]
  allow_unquoted : Bool
  allow_missing : Bool
  allow_missing_tag_name : Bool
  case_fold : Bool
  match_closing : Bool
  multiline_tag_indent_past_tag : Bool
  multiline_tag_indent_factor : Int32
  align_cdata : Bool
  html_mode : Bool
  indent_unit : Int32
  // Closure-level variables of the original tokenizer.
  mut ty : String?
  mut set_style : String?
}

///|
fn html_grabbers() -> Map[String, Array[String]] {
  {
    "dd": ["dd", "dt"],
    "dt": ["dd", "dt"],
    "li": ["li"],
    "option": ["option", "optgroup"],
    "optgroup": ["optgroup"],
    "p": [
      "address", "article", "aside", "blockquote", "dir", "div", "dl", "fieldset",
      "footer", "form", "h1", "h2", "h3", "h4", "h5", "h6", "header", "hgroup", "hr",
      "menu", "nav", "ol", "p", "pre", "section", "table", "ul",
    ],
    "rp": ["rp", "rt"],
    "rt": ["rp", "rt"],
    "tbody": ["tbody", "tfoot"],
    "td": ["td", "th"],
    "tfoot": ["tbody"],
    "th": ["td", "th"],
    "thead": ["tbody", "tfoot"],
    "tr": ["tr"],
  }
}

///|
fn make_config(indent_unit : Int32, spec : @mode.ModeSpec) -> XmlConfig {
  let html = spec.get_bool("htmlMode")
  let b = (k : String, d : Bool) => spec.get_bool(k, default=d)
  {
    auto_self_closers: if html {
      [
        "area", "base", "br", "col", "command", "embed", "frame", "hr", "img", "input",
        "keygen", "link", "meta", "param", "source", "track", "wbr", "menuitem",
      ]
    } else {
      []
    },
    implicitly_closed: if html {
      [
        "dd", "li", "optgroup", "option", "p", "rp", "rt", "tbody", "td", "tfoot",
        "th", "tr",
      ]
    } else {
      []
    },
    context_grabbers: if html {
      html_grabbers()
    } else {
      Map([])
    },
    do_not_indent: if html {
      ["pre"]
    } else {
      []
    },
    allow_unquoted: b("allowUnquoted", html),
    allow_missing: b("allowMissing", html),
    allow_missing_tag_name: b("allowMissingTagName", false),
    case_fold: b("caseFold", html),
    match_closing: b("matchClosing", true),
    multiline_tag_indent_past_tag: b("multilineTagIndentPastTag", true),
    multiline_tag_indent_factor: spec
    .get_int("multilineTagIndentFactor")
    .unwrap_or(1),
    align_cdata: b("alignCDATA", false),
    html_mode: html,
    indent_unit,
    ty: None,
    set_style: None,
  }
}

///|
#derive(Eq)
priv enum Tokenizer {
  InText
  InTag
  InAttribute(String)
  InBlock(String, String)
  Doctype(Int32)
}

///|
#derive(Eq)
priv enum StateFn {
  Base
  TagName
  CloseTagName
  Close
  CloseErr
  Attr
  AttrEq
  AttrValue
  AttrContinued
}

///|
priv struct Context {
  prev : Context?
  tag_name : String
  indent : Int32
  start_of_line : Bool
  no_indent : Bool
}

///|
priv struct XmlState {
  conf : XmlConfig
  mut tokenize : Tokenizer
  mut state : StateFn
  mut indented : Int32
  mut tag_name : String?
  mut tag_start : Int32?
  mut context : Context?
  mut string_start_col : Int32
  base_indent : Int32?
}

///|
fn lower(s : String) -> String {
  @js.to_lower(s)
}

///|
let name_chars_re : @js.RegExp = @js.RegExp::new("[\\w\\._\\-]")

///|
let hex_re : @js.RegExp = @js.RegExp::new("[a-fA-F\\d]")

///|
let digit_re : @js.RegExp = @js.RegExp::new("[\\d]")

///|
let entity_re : @js.RegExp = @js.RegExp::new("[\\w\\.\\-:]")

///|
let text_re : @js.RegExp = @js.RegExp::new("[^&<]")

///|
let quote_re : @js.RegExp = @js.RegExp::new("[\\'\\\"]")

///|
let word_re : @js.RegExp = @js.RegExp::new(
  "^[^\\s\\u00a0=<>\\\"\\']*[^\\s\\u00a0=<>\\\"\\'\\/]",
)

///|
fn run_tokenizer(stream : @mode.StringStream, st : XmlState) -> String? {
  match st.tokenize {
    InText => in_text(stream, st)
    InTag => in_tag(stream, st)
    InAttribute(q) => in_attribute(q, stream, st)
    InBlock(style, term) => in_block(style, term, stream, st)
    Doctype(d) => doctype(d, stream, st)
  }
}

///|
fn chain(stream : @mode.StringStream, st : XmlState, t : Tokenizer) -> String? {
  st.tokenize = t
  run_tokenizer(stream, st)
}

///|
fn in_text(stream : @mode.StringStream, st : XmlState) -> String? {
  let ch = stream.next()
  if ch == Some("<") {
    if stream.eat("!") is Some(_) {
      if stream.eat("[") is Some(_) {
        if stream.match_str("CDATA[") {
          chain(stream, st, InBlock("atom", "]]>"))
        } else {
          None
        }
      } else if stream.match_str("--") {
        chain(stream, st, InBlock("comment", "-->"))
      } else if stream.match_str("DOCTYPE", case_insensitive=true) {
        ignore(stream.eat_while_re(name_chars_re))
        chain(stream, st, Doctype(1))
      } else {
        None
      }
    } else if stream.eat("?") is Some(_) {
      ignore(stream.eat_while_re(name_chars_re))
      st.tokenize = InBlock("meta", "?>")
      Some("meta")
    } else {
      st.conf.ty = Some(
        if stream.eat("/") is Some(_) {
          "closeTag"
        } else {
          "openTag"
        },
      )
      st.tokenize = InTag
      Some("tag bracket")
    }
  } else if ch == Some("&") {
    let ok = if stream.eat("#") is Some(_) {
      if stream.eat("x") is Some(_) {
        stream.eat_while_re(hex_re) && stream.eat(";") is Some(_)
      } else {
        stream.eat_while_re(digit_re) && stream.eat(";") is Some(_)
      }
    } else {
      stream.eat_while_re(entity_re) && stream.eat(";") is Some(_)
    }
    Some(if ok { "atom" } else { "error" })
  } else {
    ignore(stream.eat_while_re(text_re))
    None
  }
}

///|
fn in_tag(stream : @mode.StringStream, st : XmlState) -> String? {
  let ch = stream.next().unwrap_or("")
  if ch == ">" || (ch == "/" && stream.eat(">") is Some(_)) {
    st.tokenize = InText
    st.conf.ty = Some(if ch == ">" { "endTag" } else { "selfcloseTag" })
    Some("tag bracket")
  } else if ch == "=" {
    st.conf.ty = Some("equals")
    None
  } else if ch == "<" {
    st.tokenize = InText
    st.state = Base
    st.tag_name = None
    st.tag_start = None
    let next = run_tokenizer(stream, st)
    Some(
      match next {
        Some(n) => n + " tag error"
        None => "tag error"
      },
    )
  } else if quote_re.matches(ch) {
    st.tokenize = InAttribute(ch)
    st.string_start_col = stream.column()
    run_tokenizer(stream, st)
  } else {
    ignore(stream.match_re(word_re))
    Some("word")
  }
}

///|
fn in_attribute(
  quote : String,
  stream : @mode.StringStream,
  st : XmlState,
) -> String? {
  while !stream.eol() {
    if stream.next() == Some(quote) {
      st.tokenize = InTag
      break
    }
  }
  Some("string")
}

///|
fn in_block(
  style : String,
  terminator : String,
  stream : @mode.StringStream,
  st : XmlState,
) -> String? {
  while !stream.eol() {
    if stream.match_str(terminator) {
      st.tokenize = InText
      break
    }
    ignore(stream.next())
  }
  Some(style)
}

///|
fn doctype(
  depth : Int32,
  stream : @mode.StringStream,
  st : XmlState,
) -> String? {
  while stream.next() is Some(ch) {
    if ch == "<" {
      st.tokenize = Doctype(depth + 1)
      return run_tokenizer(stream, st)
    } else if ch == ">" {
      if depth == 1 {
        st.tokenize = InText
        break
      } else {
        st.tokenize = Doctype(depth - 1)
        return run_tokenizer(stream, st)
      }
    }
  }
  Some("meta")
}

///|
fn new_context(
  st : XmlState,
  tag_name : String,
  start_of_line : Bool,
) -> Context {
  {
    prev: st.context,
    tag_name,
    indent: st.indented,
    start_of_line,
    no_indent: st.conf.do_not_indent.contains(tag_name) ||
    (match st.context {
      Some(c) => c.no_indent
      None => false
    }),
  }
}

///|
fn pop_context(st : XmlState) -> Unit {
  match st.context {
    Some(c) => st.context = c.prev
    None => ()
  }
}

///|
fn maybe_pop_context(st : XmlState, next_tag_name : String) -> Unit {
  while true {
    guard st.context is Some(c) else { return }
    match st.conf.context_grabbers.get(lower(c.tag_name)) {
      Some(g) => if !g.contains(lower(next_tag_name)) { return }
      None => return
    }
    pop_context(st)
  }
}

///|
fn run_state(
  f : StateFn,
  ty : String,
  stream : @mode.StringStream,
  st : XmlState,
) -> StateFn {
  let conf = st.conf
  match f {
    Base =>
      if ty == "openTag" {
        st.tag_start = Some(stream.column())
        TagName
      } else if ty == "closeTag" {
        CloseTagName
      } else {
        Base
      }
    TagName =>
      if ty == "word" {
        st.tag_name = Some(stream.current())
        conf.set_style = Some("tag")
        Attr
      } else if conf.allow_missing_tag_name && ty == "endTag" {
        conf.set_style = Some("tag bracket")
        run_state(Attr, ty, stream, st)
      } else {
        conf.set_style = Some("error")
        TagName
      }
    CloseTagName =>
      if ty == "word" {
        let tag_name = stream.current()
        match st.context {
          Some(c) =>
            if c.tag_name != tag_name &&
              conf.implicitly_closed.contains(lower(c.tag_name)) {
              pop_context(st)
            }
          None => ()
        }
        if (match st.context {
            Some(c) => c.tag_name == tag_name
            None => false
          }) ||
          !conf.match_closing {
          conf.set_style = Some("tag")
          Close
        } else {
          conf.set_style = Some("tag error")
          CloseErr
        }
      } else if conf.allow_missing_tag_name && ty == "endTag" {
        conf.set_style = Some("tag bracket")
        run_state(Close, ty, stream, st)
      } else {
        conf.set_style = Some("error")
        CloseErr
      }
    Close =>
      if ty != "endTag" {
        conf.set_style = Some("error")
        Close
      } else {
        pop_context(st)
        Base
      }
    CloseErr => {
      conf.set_style = Some("error")
      run_state(Close, ty, stream, st)
    }
    Attr =>
      if ty == "word" {
        conf.set_style = Some("attribute")
        AttrEq
      } else if ty == "endTag" || ty == "selfcloseTag" {
        let tag_name = st.tag_name.unwrap_or("")
        let tag_start = st.tag_start
        st.tag_name = None
        st.tag_start = None
        if ty == "selfcloseTag" ||
          conf.auto_self_closers.contains(lower(tag_name)) {
          maybe_pop_context(st, tag_name)
        } else {
          maybe_pop_context(st, tag_name)
          st.context = Some(
            new_context(st, tag_name, tag_start == Some(st.indented)),
          )
        }
        Base
      } else {
        conf.set_style = Some("error")
        Attr
      }
    AttrEq =>
      if ty == "equals" {
        AttrValue
      } else {
        if !conf.allow_missing {
          conf.set_style = Some("error")
        }
        run_state(Attr, ty, stream, st)
      }
    AttrValue =>
      if ty == "string" {
        AttrContinued
      } else if ty == "word" && conf.allow_unquoted {
        conf.set_style = Some("string")
        Attr
      } else {
        conf.set_style = Some("error")
        run_state(Attr, ty, stream, st)
      }
    AttrContinued =>
      if ty == "string" {
        AttrContinued
      } else {
        run_state(Attr, ty, stream, st)
      }
  }
}

///|
impl @mode.ModeState for XmlState with fn copy(self) {
  { ..self, }
}

///|
impl @mode.ModeState for XmlState with fn token(self, stream) {
  if self.tag_name is None && stream.sol() {
    self.indented = stream.indentation()
  }
  if stream.eat_space() {
    return None
  }
  self.conf.ty = None
  let mut style = run_tokenizer(stream, self)
  let ty = match self.conf.ty {
    Some(t) => Some(t)
    None => style
  }
  match ty {
    Some(t) if style != Some("comment") => {
      self.conf.set_style = None
      self.state = run_state(self.state, t, stream, self)
      match self.conf.set_style {
        Some(s) =>
          style = Some(
            if s == "error" {
              style.unwrap_or("") + " error"
            } else {
              s
            },
          )
        None => ()
      }
    }
    _ => ()
  }
  style
}

///|
let leading_ws_re : @js.RegExp = @js.RegExp::new("^(\\s*)")

///|
let cdata_re : @js.RegExp = @js.RegExp::new("<!\\[CDATA\\[")

///|
let tag_after_re : @js.RegExp = @js.RegExp::new("^<(\\/)?([\\w_:\\.-]*)")

///|
impl @mode.ModeState for XmlState with fn indent(self, text_after, full_line) {
  let conf = self.conf
  let mut context = self.context
  // Indent multi-line strings (e.g. css).
  if self.tokenize is InAttribute(_) {
    return Some(
      if self.tag_start == Some(self.indented) {
        self.string_start_col + 1
      } else {
        self.indented + conf.indent_unit
      },
    )
  }
  if context is Some(c) && c.no_indent {
    return None
  }
  if !(self.tokenize is InTag) && !(self.tokenize is InText) {
    return Some(
      match leading_ws_re.exec(full_line) {
        Some(m) => m.text().length()
        None => 0
      },
    )
  }
  // Indent the starts of attribute names.
  match self.tag_name {
    Some(tn) =>
      return Some(
        if conf.multiline_tag_indent_past_tag {
          self.tag_start.unwrap_or(0) + tn.length() + 2
        } else {
          self.tag_start.unwrap_or(0) +
          conf.indent_unit * conf.multiline_tag_indent_factor
        },
      )
    None => ()
  }
  if conf.align_cdata && cdata_re.matches(text_after) {
    return Some(0)
  }
  match tag_after_re.exec(text_after) {
    Some(m) =>
      if m.group(1) is Some(_) {
        // Closing tag spotted
        let name = m.group(2).unwrap_or("")
        while context is Some(c) {
          if c.tag_name == name {
            context = c.prev
            break
          } else if conf.implicitly_closed.contains(lower(c.tag_name)) {
            context = c.prev
          } else {
            break
          }
        }
      } else {
        // Opening tag spotted
        let name = lower(m.group(2).unwrap_or(""))
        while context is Some(c) {
          match conf.context_grabbers.get(lower(c.tag_name)) {
            Some(g) if g.contains(name) => context = c.prev
            _ => break
          }
        }
      }
    None => ()
  }
  while context is Some(c) && c.prev is Some(p) && !c.start_of_line {
    context = Some(p)
  }
  match context {
    Some(c) => Some(c.indent + conf.indent_unit)
    None => Some(self.base_indent.unwrap_or(0))
  }
}

///|
impl @mode.ModeState for XmlState with fn get(self, key) {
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
      if self.state == AttrValue {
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
impl @mode.ModeState for XmlState with fn set(self, key, v) {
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
  let conf = make_config(config.indent_unit, spec)
  let html = conf.html_mode
  let m = @mode.Mode::new(
    "xml",
    base => {
      let st : XmlState = {
        conf,
        tokenize: InText,
        state: Base,
        indented: base,
        tag_name: None,
        tag_start: None,
        context: None,
        string_start_col: 0,
        base_indent: if base == 0 {
          None
        } else {
          Some(base)
        },
      }
      st
    },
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
