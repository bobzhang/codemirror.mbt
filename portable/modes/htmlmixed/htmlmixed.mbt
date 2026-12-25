///|
priv enum Child {
  JavaScript(@javascript.State)
  Css(@css.State)
  Custom(EmbeddedMode)
  Plain
}

///|
struct State {
  html : @xml.State
  routing : Routing
  mut embedded : (Closing, Child)?
  indent_unit : Int32
  mut tags : Map[String, TagFactory]?
}

///|
/// Highlight HTML with its default embedded JavaScript, CSS and plain-text modes.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  xml_options~ : Map[String, Json] = {},
) -> State {
  let options = xml_options.copy()
  options["htmlMode"] = Json::boolean(true)
  {
    html: @xml.State::new(options~, indent_unit~),
    routing: { in_tag: None, },
    embedded: None,
    indent_unit,
    tags: None,
  }
}

///|
fn Child::reader(
  self : Child,
  source : @tokenizer.Line,
  raw : Bool,
) -> (Int32, Int32) -> (Int32, String?) {
  match self {
    JavaScript(s) =>
      if raw {
        s.raw_line_reader(source)
      } else {
        let read = s.line_reader(source)
        (_, pos) => read(pos)
      }
    Css(s) =>
      if raw {
        s.raw_line_reader(source)
      } else {
        let read = s.line_reader(source)
        (_, pos) => read(pos)
      }
    Custom(m) => (m.read)(source)
    Plain => (_, _) => (source.text.length(), None)
  }
}

///|
/// Find the closing delimiter once per embedded section. Keep the delimiter in
/// the child input because its initial '<' and '/' can complete a child token.
fn Child::bounded_reader(
  self : Child,
  closing : Closing,
  source : @tokenizer.Line,
  from : Int32,
) -> (Int32, (Int32, Int32) -> (Int32, String?)) {
  let line = source.text
  guard (closing.find)(line, from, line.length()) is Some(close) else {
    return (line.length(), self.reader(source, false))
  }
  let end = close +
    line
    .unsafe_view(start=close, end=line.length())
    .find_code_unit('>')
    .unwrap() +
    1
  let origin = if from > 0 &&
    line.get(from) is Some(c) &&
    c.is_trailing_surrogate() {
    from - 1
  } else {
    from
  }
  let read = self.reader(source.segment(origin, end), false)
  (
    close,
    (start, pos) => {
      let (next, style) = read(start - origin, pos - origin)
      (origin + next, style)
    },
  )
}

///|
/// Read one line and keep the HTML and active embedded language state.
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
/// Read one mixed HTML token at a scalar boundary, preserving embedded state.
pub fn State::line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32) -> (Int32, String?) {
  let read = self.reader(source, false)
  pos => {
    while true {
      let (end, style) = read(pos, pos)
      if end != pos || pos >= source.text.length() {
        break (end, style)
      }
    } nobreak {
      abort("unreachable")
    }
  }
}

///|
/// Read one HTMLMixed transition. Hosts can preserve a non-empty token prefix
/// and observe zero-width child callbacks before they retry.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  self.reader(source, true)
}

///|
fn State::reader(
  self : State,
  source : @tokenizer.Line,
  raw : Bool,
) -> (Int32, Int32) -> (Int32, String?) {
  let line = source.text
  let html = self.html.raw_line_reader(source)
  let mut owner : Closing? = None
  let mut bounded_from = 0
  let mut active_reader : (Int32, (Int32, Int32) -> (Int32, String?))? = None
  (start, pos) => {
    if self.embedded is Some((closing, child)) {
      if !(owner is Some(last) && physical_equal(last, closing)) {
        active_reader = None
        owner = Some(closing)
      }
      // Raw hosts observe one physical child callback, including lookahead
      // beyond a candidate closing tag, then clip the returned token like
      // the editor. A progressive consumer can bound its entire scan instead.
      if raw {
        let from = if pos < 0 {
          (line.length() + pos).max(0)
        } else {
          pos.min(line.length())
        }
        if (closing.at)(line, from, line.length()) {
          self.embedded = None
          active_reader = None
          return (pos, None)
        }
        let read = match active_reader {
          Some((_, cached)) => cached
          None => {
            let reader = child.reader(source, true)
            active_reader = Some((line.length(), reader))
            reader
          }
        }
        let (end, style) = read(start, pos)
        return (closing.clip(source.physical_view(), start, end), style)
      }
      let (close, read) = match active_reader {
        Some(pair) if bounded_from <= pos && pos <= pair.0 => pair
        _ => {
          bounded_from = pos
          let pair = child.bounded_reader(closing, source, pos)
          active_reader = Some(pair)
          pair
        }
      }
      if close == pos && pos < line.length() {
        self.embedded = None
        active_reader = None
        return (pos, None)
      } else {
        let (end, style) = read(start, pos)
        return (closing.clip(source.physical_view(), start, end), style)
      }
    }
    let (end, style) = html(start, pos)
    if self.routing.in_tag is None && !tag_style(style) {
      return (end, style)
    }
    let current = @lexer.token_text(source.physical_view(), start, end)
    let tag = () => {
      self.html
      .tag_name()
      .map(n => {
        if self.tags is Some(_) {
          @case_mapping.lowercase(n[:])
        } else {
          n.to_lower()
        }
      })
    }
    if self.routing.observe(
        style,
        current,
        tag,
        end >= line.length(),
        n => default_tag(n) || (self.tags is Some(tags) && tags.contains(n)),
        (name, attrs) => {
          let base = self.html.indent("").unwrap_or(0)
          if self.tags is Some(tags) &&
            tags.get(name) is Some(create) &&
            create(attr => attr_value(attrs, attr), base) is Some(child) {
            return Custom(child)
          }
          if !default_tag(name) {
            return Plain
          }
          match mode_for_tag_fragment(name, attrs) {
            "javascript" =>
              JavaScript(
                @javascript.State::new(indent_unit=self.indent_unit, base~),
              )
            "css" => Css(@css.State::new(indent_unit=self.indent_unit, base~))
            _ => Plain
          }
        },
        Plain,
      )
      is Some((name, child)) {
      self.embedded = Some((Closing::named(name), child))
      active_reader = None
    }
    (end, style)
  }
}

///|
/// Whether embedded HTML has finished a root element, comment or declaration.
pub fn State::at_document_level(self : State) -> Bool {
  self.embedded is None && self.html.at_document_level()
}

///|
/// Predict indentation using the active embedded mode or the enclosing HTML.
pub fn State::indent(
  self : State,
  text_after : String,
  full_line? : String,
) -> Int32? {
  if !closing_indent(text_after) && self.embedded is Some((_, child)) {
    return match child {
      JavaScript(s) => s.indentation(text_after)
      Css(s) => Some(s.indent(text_after))
      Custom(m) => (m.indent)(text_after, full_line)
      Plain => None
    }
  }
  self.html.indent(text_after, full_line?)
}

///|
/// Tokenize a complete HTML document into line-relative UTF-16 spans.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// A stateful embedded mode. The reader receives one physical line, then
/// the original token start and current UTF-16 position for each callback.
pub struct EmbeddedMode {
  read : (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?)
  indent : (String, String?) -> Int32?
}

///|
#alias(new, pending_deprecated="Use `EmbeddedMode(...)` instead")
pub fn EmbeddedMode::EmbeddedMode(
  read : (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?),
  indent~ : (String, String?) -> Int32? = (_, _) => None,
) -> EmbeddedMode {
  { read, indent, }
}

///|
/// Read attributes and the base indentation after an opening tag. Return
/// None to keep HTMLMixed's normal script or style choice.
pub type TagFactory = ((String) -> String, Int32) -> EmbeddedMode?

///|
/// Create an HTMLMixed reader with additional literal tag names or custom
/// script and style language rules. Each matching opening creates a child.
pub fn with_tags(
  tags : Map[String, TagFactory],
  indent_unit~ : Int32 = 2,
) -> EmbeddedMode {
  let state = State::new(indent_unit~)
  state.tags = Some(tags.copy())
  EmbeddedMode::new(line => state.raw_line_reader(line), indent=(after, full) => {
    state.indent(after, full_line?=full)
  })
}
