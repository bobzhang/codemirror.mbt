///|
/// A fresh stateful highlighter for a fenced block. Its tokens use UTF-16
/// offsets relative to the line, including any leading indentation.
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
priv enum Child {
  Html(@htmlmixed.State)
  Fence(FencedMode)
}

///|
pub struct State {
  priv markdown : MdState[Child]
}

///|
fn builtin_fence(name : String, indent_unit : Int32) -> FencedMode? {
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
        FencedMode::new((line, tab) => js.tokenize_line(line, tab_size=tab), indent=(
          after,
          _,
        ) => js.indentation(after)),
      )
    }
    "css" | "text/css" => {
      let css = @css.State::new(indent_unit~)
      Some(
        FencedMode::new((line, tab) => css.tokenize_line(line, tab_size=tab), indent=(
          after,
          _,
        ) => Some(css.indent(after))),
      )
    }
    "html" | "htmlmixed" | "text/html" => {
      let html = @htmlmixed.State::new(indent_unit~)
      Some(
        FencedMode::new((line, tab) => html.tokenize_line(line, tab_size=tab), indent=(
          after,
          full_line,
        ) => html.indent(after, full_line?)),
      )
    }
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
    let mode = match resolve_fence(name) {
      Some(custom) => Some(custom)
      None => builtin_fence(name, indent_unit)
    }
    mode.map(m => Fence(m))
  }
  {
    markdown: MdState::new(
      Conf::new(
        options,
        () => Html(@htmlmixed.State::new(indent_unit~)),
        start_fence,
        child => {
          match child {
            Html(s) => s.at_document_level()
            Fence(_) => false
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
  let source = @tokenizer.Line::new(text, tab_size~)
  let mut html : (@htmlmixed.State, (Int32) -> (Int32, String?))? = None
  // The outer parser owns a closing fence independently of whether the
  // child would emit whitespace, one broad token, or no tokens at all.
  let indent_end = source.whitespace_end()
  let close_after_indent = indent_end > 0 &&
    self.markdown.fence is Some(opening) &&
    self.markdown.indentation <=
    self.markdown.list_stack.last().unwrap_or(0) + 3 &&
    is_fence_end(text, indent_end, opening)
  let mut fenced : Array[@tokenizer.Span]? = None
  let mut fence_index = 0
  let mut same_line = false
  let cursor : Cursor[Child] = {
    string: text,
    pos: 0,
    start: 0,
    line_text: () => text,
    next_line: () => next_line,
    visual_column: offset => source.column(offset),
    delegate: (child, start, pos) => {
      match child {
        Html(s) => {
          let read = match html {
            Some((state, read)) if physical_equal(state, s) => read
            _ => {
              let fn_ = s.line_reader(source)
              html = Some((s, fn_))
              fn_
            }
          }
          let (end, style) = read(pos)
          (start, end, style)
        }
        Fence(mode) => {
          if close_after_indent && pos < indent_end {
            return (start, indent_end, None)
          }
          let spans = match fenced {
            Some(tokens) => tokens
            None => {
              let tokens = (mode.tokenize_line)(text, tab_size)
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
    Some(Html(s)) => s.indent(after, full_line?)
    Some(Fence(m)) => (m.indent)(after, full_line)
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
