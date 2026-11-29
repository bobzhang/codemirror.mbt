///|
/// A fresh stateful highlighter for a fenced block. Its tokens use UTF-16
/// offsets relative to the line, including any leading indentation. Markdown
/// preserves the styles and scalar-aligned spans supplied by the resolver.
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
fn builtin_fence(name : String, indent_unit : Int32) -> Child? {
  let name = name.to_lower()
  match name {
    "javascript"
    | "js"
    | "text/javascript"
    | "application/javascript"
    | "typescript"
    | "ts"
    | "application/typescript"
    | "text/typescript"
    | "json"
    | "application/json"
    | "jsonld"
    | "application/ld+json" => {
      let dialect : @javascript.Dialect = match name {
        "typescript" | "ts" | "application/typescript" | "text/typescript" =>
          TypeScript
        "json" | "application/json" => Json
        "jsonld" | "application/ld+json" => JsonLd
        _ => JavaScript
      }
      let js = @javascript.State::new(dialect~, indent_unit~)
      Some(
        Raw({
          read: source => js.raw_line_reader(source),
          indent: (after, _) => js.indentation(after),
          html_ended: () => false,
        }),
      )
    }
    "css" | "text/css" => {
      let css = @css.State::new(indent_unit~)
      Some(
        Raw({
          read: source => css.raw_line_reader(source),
          indent: (after, _) => Some(css.indent(after)),
          html_ended: () => false,
        }),
      )
    }
    "html" | "htmlmixed" | "text/html" => Some(html_child(indent_unit))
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
  if text.is_empty() {
    ignore(blank_line(self.markdown))
    return []
  }
  let read = self.raw_line_reader(
    @tokenizer.Line::new(text, tab_size~),
    next_line?,
  )
  @lexer.spans_from_code_units(text, pos => {
    for _ in 0..<10 {
      let (end, style) = read(pos, pos)
      if end > pos {
        break (end, style)
      }
    } nobreak {
      abort("Markdown mode did not advance")
    }
  })
}

///|
/// Read one Markdown transition on a physical line. A host can retain its
/// original token start and handle zero-width transitions.
pub fn State::raw_line_reader(
  self : State,
  source : @tokenizer.Line,
  next_line? : String,
) -> (Int32, Int32) -> (Int32, String?) {
  let text = source.text
  let mut raw : (Builtin, (Int32, Int32) -> (Int32, String?))? = None
  let mut fenced : Array[@tokenizer.Span]? = None
  let mut fence_index = 0
  let mut same_line = false
  let cursor : Cursor[Child] = {
    string: text,
    line_start: source.start,
    pos: 0,
    start: 0,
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
          let spans = match fenced {
            Some(tokens) => tokens
            None => {
              let tokens = (mode.tokenize_line)(text, source.tab_size())
              fenced = Some(tokens)
              tokens
            }
          }
          while fence_index < spans.length() && spans[fence_index].end <= pos {
            fence_index += 1
          }
          guard fence_index < spans.length() else {
            return (start, text.length(), None)
          }
          let span = spans[fence_index]
          if pos < span.start {
            (start, span.start, None)
          } else {
            (start, span.end, span.style)
          }
        }
      }
    },
  }
  (start, pos) => {
    cursor.start = start
    cursor.pos = pos
    let style = self.markdown.read(cursor, same_line)
    same_line = true
    (cursor.pos, style)
  }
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
