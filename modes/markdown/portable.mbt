///|
/// A fresh stateful highlighter for a fenced block. Its tokens use UTF-16
/// offsets relative to the line, including any leading indentation. Markdown
/// preserves the styles and scalar-aligned spans supplied by the resolver.
/// The tokenizer receives each physical content line, including blank lines.
pub struct FencedMode {
  tokenize_line : (String, Int32) -> Array[@tokenizer.Span]
  indent : (String, String?) -> Int32?
}

///|
pub fn FencedMode::new(
  tokenize_line : (String, Int32) -> Array[@tokenizer.Span],
  indent~ : (String, String?) -> Int32? = (_, _) => None,
) -> FencedMode {
  { tokenize_line, indent, }
}

///|
fn FencedMode::line_reader(
  self : FencedMode,
  line : String,
  tab_size : Int32,
) -> (Int32) -> (Int32, String?) {
  let spans = (self.tokenize_line)(line, tab_size)
  let mut index = 0
  pos => {
    while index < spans.length() && spans[index].end <= pos {
      index += 1
    }
    guard index < spans.length() else { return (line.length(), None) }
    let span = spans[index]
    if pos < span.start {
      (span.start, None)
    } else {
      (span.end, span.style)
    }
  }
}

///|
priv struct Builtin {
  read : (@tokenizer.Line) -> (Int32, Int32) -> (Int32, String?)
  indent : (String, String?) -> Int32?
  html_ended : () -> Bool
}

///|
priv enum Child {
  Raw(Builtin)
  Custom(FencedMode)
}

///|
fn html_child(indent_unit : Int32) -> Child {
  let html = @htmlmixed.State::new(indent_unit~)
  Raw({
    read: source => html.raw_line_reader(source),
    indent: (after, full_line) => html.indent(after, full_line?),
    html_ended: () => html.at_document_level(),
  })
}

///|
pub struct State {
  priv markdown : MdState[Child]
}

///|
let json_mime_re : @string.Regex = re"^[A-Za-z0-9_\-]+/[A-Za-z0-9_\-]+\+json$"

///|
fn builtin_fence(name : String, indent_unit : Int32) -> Child? {
  // mode/meta folds display names and aliases, then the mode registry looks
  // up the resulting mode or MIME key using its original case.
  let spec = match name.to_lower() {
    "javascript" | "js" | "node" | "ecmascript" => "text/javascript"
    "typescript" | "ts" => "application/typescript"
    "json" | "json5" => "application/json"
    "jsonld" | "json-ld" => "application/ld+json"
    "css" => "text/css"
    "less" => "text/x-less"
    "scss" => "text/x-scss"
    "closure stylesheets (gss)" => "text/x-gss"
    "html" | "xhtml" => "text/html"
    _ => name
  }
  let dialect : @javascript.Dialect? = match spec {
    "text/javascript"
    | "text/ecmascript"
    | "application/javascript"
    | "application/x-javascript"
    | "application/ecmascript" => Some(JavaScript)
    "text/typescript" | "application/typescript" => Some(TypeScript)
    "application/json" | "application/x-json" | "application/manifest+json" =>
      Some(Json)
    "application/ld+json" => Some(JsonLd)
    _ if spec.has_suffix("+json") && json_mime_re.execute(spec[:]) is Some(_) =>
      Some(Json)
    _ => None
  }
  if dialect is Some(dialect) {
    let js = @javascript.State::new(dialect~, indent_unit~)
    return Some(
      Raw({
        read: source => js.raw_line_reader(source),
        indent: (after, _) => js.indentation(after),
        html_ended: () => false,
      }),
    )
  }
  let css_dialect : @css.Dialect? = match spec {
    "text/css" => Some(Css)
    "text/x-scss" => Some(Scss)
    "text/x-less" => Some(Less)
    "text/x-gss" => Some(Gss)
    _ => None
  }
  if css_dialect is Some(dialect) {
    let css = @css.State::new(dialect~, indent_unit~)
    return Some(
      Raw({
        read: source => css.raw_line_reader(source),
        indent: (after, _) => Some(css.indent(after)),
        html_ended: () => false,
      }),
    )
  }
  match spec {
    "htmlmixed" | "text/html" => Some(html_child(indent_unit))
    _ => None
  }
}

///|
/// Start a Markdown document. The optional resolver can supply a fresh state
/// for each fence. Built-in names cover JavaScript, TypeScript, JSON, CSS and
/// HTML. An unrecognized fence gets the Markdown code style.
pub fn State::new(
  options~ : Map[String, Json] = {},
  indent_unit~ : Int32 = 2,
  resolve_fence~ : (String) -> FencedMode? = _ => None,
) -> State {
  let start_fence = (name : String) => {
    match resolve_fence(name) {
      Some(custom) => Some(Custom(custom))
      None => builtin_fence(name, indent_unit)
    }
  }
  {
    markdown: MdState::new(
      Conf::new(
        options,
        () => html_child(indent_unit),
        start_fence,
        child => {
          match child {
            Raw(m) => (m.html_ended)()
            Custom(_) => false
          }
        },
        false,
      ),
    ),
  }
}

///|
/// Read a physical line. A SETEXT underline on the following line changes the
/// current line's style, so pass that line when it is available.
pub fn State::tokenize_line(
  self : State,
  text : String,
  next_line? : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  if self.markdown.local_state is Some(Custom(child)) &&
    @tokenizer.whitespace_end(text, 0) == text.length() {
    // Markdown resets its paragraph state on a blank line. A stateful
    // line-oriented fence also observes that physical content line once.
    ignore(blank_line(self.markdown))
    return @tokenizer.spans(text, child.line_reader(text, tab_size)).collect()
  }
  if text.is_empty() {
    ignore(blank_line(self.markdown))
    return []
  }
  let source = @tokenizer.Line::new(text, tab_size~)
  let mut raw : (Builtin, (Int32, Int32) -> (Int32, String?))? = None
  let mut fenced : ((Int32) -> (Int32, String?))? = None
  let ahead = Lookahead::new(text)
  let mut same_line = false
  let cursor : Cursor[Child] = {
    string: text,
    line_start: 0,
    pos: 0,
    start: 0,
    lookahead: () => ahead,
    line_text: () => text,
    next_line: () => next_line,
    visual_column: offset => source.column(offset),
    delegate: (child, start, pos) => {
      match child {
        Raw(s) => {
          let read = match raw {
            Some((state, read)) if physical_equal(state, s) => read
            _ => {
              let fn_ = (s.read)(source)
              raw = Some((s, fn_))
              fn_
            }
          }
          let (end, style) = read(start, pos)
          (start, end, style)
        }
        Custom(mode) => {
          let read = match fenced {
            Some(cached) => cached
            None => {
              let reader = mode.line_reader(text, tab_size)
              fenced = Some(reader)
              reader
            }
          }
          let (end, style) = read(pos)
          (start, end, style)
        }
      }
    },
  }
  @lexer.spans_from_code_units(text, pos => {
    cursor.start = pos
    cursor.pos = pos
    for _ in 0..<10 {
      let style = self.markdown.read(cursor, same_line)
      same_line = true
      if cursor.pos > pos {
        break (cursor.pos, style)
      }
    } nobreak {
      abort("Markdown mode did not advance")
    }
  })
}

///|
/// Predict indentation when the active HTML or fenced mode provides it.
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  match self.markdown.active_child() {
    Some(Raw(m)) => (m.indent)(after, full_line)
    Some(Custom(m)) => (m.indent)(after, full_line)
    None => None
  }
}

///|
/// Highlight a complete document, providing one-line lookahead for SETEXT
/// headings and continuing nested language state over physical lines.
pub fn tokenize(
  text : String,
  options~ : Map[String, Json] = {},
  tab_size~ : Int32 = 8,
  resolve_fence~ : (String) -> FencedMode? = _ => None,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(options~, resolve_fence~)
  let lines = @tokenizer.lines(text)
  let result = []
  let mut current = lines.next()
  while current is Some(line) {
    let next_line = lines.next()
    result.push(state.tokenize_line(line, next_line?, tab_size~))
    current = next_line
  }
  result
}
