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
  match_closing : Bool
  multiline_tag_indent_past_tag : Bool
  multiline_tag_indent_factor : Int32
  align_cdata : Bool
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
fn make_config(indent_unit : Int32, options : Map[String, Json]) -> XmlConfig {
  let b = (key : String, default : Bool) => {
    match options.get(key) {
      Some(True) => true
      Some(False | Null) => false
      Some(Number(n, ..)) => n != 0
      Some(String(v)) => !v.is_empty()
      Some(_) => true
      None => default
    }
  }
  let html = b("htmlMode", false)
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
    match_closing: b("matchClosing", true),
    multiline_tag_indent_past_tag: b("multilineTagIndentPastTag", true),
    multiline_tag_indent_factor: match options.get("multilineTagIndentFactor") {
      Some(Number(n, ..)) => n.to_int()
      _ => 1
    },
    align_cdata: b("alignCDATA", false),
    indent_unit,
    ty: None,
    set_style: None,
  }
}

///|
priv enum Tokenizer {
  InText
  InTag
  InAttribute(UInt16)
  InBlock(String, String)
  Doctype(Int32)
}

///|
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
  enclosing_line_start : Bool
  // Cached indentation of the enclosing line so inline siblings share it.
  enclosing_indent : Int32
  no_indent : Bool
}

///|
struct State {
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
  @case_mapping.lowercase(s[:])
}

///|
fn new_context(st : State, tag_name : String, start_of_line : Bool) -> Context {
  {
    prev: st.context,
    tag_name,
    indent: st.indented,
    start_of_line,
    enclosing_line_start: start_of_line ||
    (st.context is Some(parent) && parent.enclosing_line_start),
    enclosing_indent: match st.context {
      Some(parent) => parent.line_indent()
      None => st.indented
    },
    no_indent: st.conf.do_not_indent.contains(tag_name) ||
    (match st.context {
      Some(c) => c.no_indent
      None => false
    }),
  }
}

///|
fn Context::line_indent(self : Context) -> Int32 {
  if self.start_of_line {
    self.indent
  } else {
    self.enclosing_indent
  }
}

///|
fn pop_context(st : State) -> Unit {
  match st.context {
    Some(c) => st.context = c.prev
    None => ()
  }
}

///|
fn maybe_pop_context(st : State, next_tag_name : String) -> Unit {
  guard !st.conf.context_grabbers.is_empty() else { return }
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
fn run_state(f : StateFn, ty : String, stream : Cursor, st : State) -> StateFn {
  let conf = st.conf
  match f {
    Base =>
      if ty == "openTag" {
        st.tag_start = Some((stream.column)())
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
        let self_closing = ty == "selfcloseTag" ||
          (
            !conf.auto_self_closers.is_empty() &&
            conf.auto_self_closers.contains(lower(tag_name))
          )
        maybe_pop_context(st, tag_name)
        if !self_closing {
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
fn State::read_token(self : State, stream : Cursor) -> String? {
  if stream.line.get(stream.pos) is Some(c) && @tokenizer.is_space(c) {
    stream.pos = if self.tokenize is InText &&
      stream.text_stop is Some(delimiter) &&
      @tokenizer.is_space(delimiter) {
      @lexer.take_while(stream.line, stream.pos + 1, c => {
        c != delimiter && @tokenizer.is_space(c)
      })
    } else {
      @tokenizer.whitespace_end(stream.line, stream.pos)
    }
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
/// Compute indentation from the current XML/HTML parser context.
pub fn State::indent(
  self : State,
  text_after : String,
  full_line~ : String = "",
  ignore_tag~ : Bool = false,
) -> Int32? {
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
    return Some(@tokenizer.whitespace_end(full_line, 0))
  }
  // Indent the starts of attribute names.
  match self.tag_name {
    Some(tn) if !ignore_tag =>
      return Some(
        if conf.multiline_tag_indent_past_tag {
          self.tag_start.unwrap_or(0) + tn.length() + 2
        } else {
          self.tag_start.unwrap_or(0) +
          conf.indent_unit * conf.multiline_tag_indent_factor
        },
      )
    _ => ()
  }
  if conf.align_cdata && text_after.contains("<![CDATA[") {
    return Some(0)
  }
  if text_after.get(0) == Some('<') {
    let closing = text_after.get(1) == Some('/')
    let from = if closing { 2 } else { 1 }
    let end = @lexer.take_while(text_after, from, c => name_unit(c) || c == ':')
    let name = text_after[from:end].to_owned()
    if closing {
      // Closing tag spotted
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
      let name = lower(name)
      while context is Some(c) {
        match conf.context_grabbers.get(lower(c.tag_name)) {
          Some(g) if g.contains(name) => context = c.prev
          _ => break
        }
      }
    }
  }
  match context {
    Some(c) => Some(c.line_indent() + conf.indent_unit)
    None => Some(self.base_indent.unwrap_or(0))
  }
}

///|
fn start_state(conf : XmlConfig, base : Int32) -> State {
  {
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
}

///|
/// Start an XML document. Pass the CodeMirror XML options, e.g. `{ "htmlMode": true }` for HTML.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  options~ : Map[String, Json] = {},
  indent_unit~ : Int32 = 2,
  base_indent~ : Int32 = 0,
) -> State {
  start_state(make_config(indent_unit, options), base_indent)
}

///|
/// Tokenize one line. Tabs expand to eight columns by default.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(
    line,
    self.line_reader(@tokenizer.Line::new(line, tab_size~)),
  ).collect()
}

///|
/// Read one token at a scalar-aligned UTF-16 offset in an immutable line.
pub fn State::line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32) -> (Int32, String?) {
  let read = self.raw_line_reader(source)
  pos => read(pos, pos)
}

///|
/// End plain XML text at the supplied single-unit character. A surrogate
/// delimiter is ignored so that the returned end is always a scalar boundary.
pub fn State::line_reader_until(
  self : State,
  source : @tokenizer.Line,
  delimiter : UInt16,
) -> (Int32) -> (Int32, String?) {
  let stop = if delimiter.is_leading_surrogate() ||
    delimiter.is_trailing_surrogate() {
    None
  } else {
    Some(delimiter)
  }
  let read = self.reader(source, stop)
  pos => read(pos, pos)
}

///|
/// Read one child transition at the current UTF-16 position while retaining
/// the enclosing token start. A transition can return an empty token.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  self.reader(source, None)
}

///|
fn State::reader(
  self : State,
  source : @tokenizer.Line,
  text_stop : UInt16?,
) -> (Int32, Int32) -> (Int32, String?) {
  let line = source.text
  let mut pos = 0
  let stream : Cursor = {
    physical: source.physical_view(),
    line,
    trailing_slashes_end: 0,
    text_stop,
    start: 0,
    pos: 0,
    column: () => @lexer.token_column(source, pos),
  }
  (start, i) => {
    if i == source.start && self.tag_name is None {
      self.indented = source.indentation()
    }
    if i != stream.pos {
      stream.trailing_slashes_end = 0
    }
    pos = start
    stream.start = start
    stream.pos = i
    let style = self.read_token(stream)
    (stream.pos, style)
  }
}

///|
/// The complete Unicode name of the current tag. A raw host position can
/// bisect a scalar, leaving no valid name for embedded-language lookup.
pub fn State::tag_name(self : State) -> String? {
  guard self.tag_name is Some(name) else { return None }
  if !name.is_empty() &&
    (
      name[0].is_trailing_surrogate() ||
      name[name.length() - 1].is_leading_surrogate()
    ) {
    None
  } else {
    Some(name)
  }
}

///|
/// Tokenize XML or HTML into scalar-aligned, line-relative UTF-16 offsets.
pub fn tokenize(
  text : String,
  options~ : Map[String, Json] = {},
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(options~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Treat an attribute supplied by an embedded expression as complete.
pub fn State::skip_attribute(self : State) -> Unit {
  if self.state is AttrValue {
    self.state = Attr
  }
}

///|
/// Whether the XML parser currently has an open element.
pub fn State::in_element(self : State) -> Bool {
  self.context is Some(_)
}

///|
/// Whether an open enclosing element started its line.
pub fn State::element_starts_line(self : State) -> Bool {
  self.context is Some(c) && c.enclosing_line_start
}

///|
/// Whether a surrounding language can resume after an HTML block.
pub fn State::at_document_level(self : State) -> Bool {
  self.tag_start is None && self.context is None && self.tokenize is InText
}
