///|
priv enum Child {
  JavaScript(@javascript.State)
  Css(@css.State)
  Plain
}

///|
pub struct State {
  priv html : @xml.State
  priv routing : Routing
  priv mut embedded : (Closing, Child)?
  priv indent_unit : Int32
}

///|
/// Highlight HTML with its default embedded JavaScript, CSS and plain-text modes.
pub fn State::new(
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
  }
}

///|
fn Child::reader(
  self : Child,
  source : @tokenizer.Line,
) -> (Int32) -> (Int32, String?) {
  match self {
    JavaScript(s) => s.line_reader(source)
    Css(s) => s.line_reader(source)
    Plain => _ => (source.text.length(), None)
  }
}

///|
/// Read one line and keep the HTML and active embedded language state.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  let html = self.html.line_reader(source)
  let mut read_local = self.embedded.map(pair => pair.1.reader(source))
  @tokenizer.spans(line, pos => {
    if self.embedded is Some((closing, _)) && read_local is Some(read) {
      if (closing.at)(line, pos, line.length()) {
        self.embedded = None
        read_local = None
      } else {
        let (end, style) = read(pos)
        return (closing.clip(line, pos, end), style)
      }
    }
    let (end, style) = html(pos)
    let current = line[pos:end].to_owned()
    let tag = self.html.tag_name().map(n => n.to_lower())
    if self.routing.observe(
        style,
        current,
        tag,
        end == line.length(),
        default_tag,
        default_mode,
      )
      is Some((name, mode)) {
      let base = self.html.indent("").unwrap_or(0)
      let child : Child = match mode {
        "javascript" =>
          JavaScript(
            @javascript.State::new(indent_unit=self.indent_unit, base~),
          )
        "css" => Css(@css.State::new(indent_unit=self.indent_unit, base~))
        _ => Plain
      }
      self.embedded = Some((Closing::named(name), child))
      read_local = Some(child.reader(source))
    }
    (end, style)
  }).collect()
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
