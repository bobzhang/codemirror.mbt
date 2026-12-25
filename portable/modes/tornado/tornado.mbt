///|
let keywords : Set[String] = Set::from_array([
  "and", "as", "assert", "autoescape", "block", "break", "class", "comment", "context",
  "continue", "datetime", "def", "del", "elif", "else", "end", "escape", "except",
  "exec", "extends", "false", "finally", "for", "from", "global", "if", "import",
  "in", "include", "is", "json_encode", "lambda", "length", "linkify", "load", "module",
  "none", "not", "or", "pass", "print", "put", "raise", "raw", "return", "self",
  "set", "squeeze", "super", "true", "try", "url_escape", "while", "with", "without",
  "xhtml_escape", "yield",
])

///|
let longest_keyword : Int32 = keywords
  .iter()
  .fold(init=0, (n, word) => n.max(word.length()))

///|
struct InnerState {
  mut close : UInt16?
}

///|
fn keyword_width(line : String, pos : Int32) -> Int32 {
  let from = if pos < 0 { (line.length() + pos).max(0) } else { pos }
  guard line.get(from) is Some('a'..<='z') else { return 0 }
  let mut end = from + 1
  while line.get(end) is Some(c) && @lexer.ascii_word(c) {
    if end - from == longest_keyword {
      return 0
    }
    end += 1
  }
  if keywords.contains(line.unsafe_view(start=from, end~).to_owned()) {
    end - from
  } else {
    0
  }
}

///|
pub fn InnerState::read_token(
  self : InnerState,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  if self.close is Some(close) {
    if line.get(pos) == Some(close) && line.get(pos + 1) == Some('}') {
      self.close = None
      return (pos + 2, Some("tag"))
    }
    // The upstream callback consumes one code unit before testing the keyword.
    let next = if pos < line.length() { pos + 1 } else { pos }
    let width = keyword_width(line, next)
    if width > 0 {
      (next + width, Some("keyword"))
    } else {
      (next, Some(if close == '#' { "comment" } else { "string" }))
    }
  } else {
    guard pos >= 0 && pos < line.length() else {
      return (if pos < 0 { pos + 1 } else { pos }, None)
    }
    let rest = line.unsafe_view(start=pos, end=line.length())
    guard rest.find_code_unit('{') is Some(offset) else {
      return (line.length(), None)
    }
    let next = pos + offset + 1
    match line.get(next) {
      Some('{' | '%' | '#' as tag) => {
        self.close = Some(if tag == '{' { '}' } else { tag })
        (next + 1, Some("tag"))
      }
      _ => (next, None)
    }
  }
}

///|
struct State {
  inner : InnerState
  html : @htmlmixed.State?
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  inner_only~ : Bool = false,
  indent_unit~ : Int32 = 2,
) -> State {
  {
    inner: InnerState::new(),
    html: if inner_only {
      None
    } else {
      Some(@htmlmixed.State::new(indent_unit~))
    },
  }
}

///|
pub fn State::indent(
  self : State,
  after : String,
  full_line? : String,
) -> Int32? {
  match self.html {
    None => None
    Some(html) => html.indent(after, full_line?)
  }
}

///|
/// Advance the HTML and Tornado readers independently. Each overlay style
/// lasts until its reader advances, including across several HTML tokens.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let base = match self.html {
    None => _ => (line.length(), None)
    Some(html) => {
      let read = html.raw_line_reader(@tokenizer.Line::new(line, tab_size~))
      pos => read(pos, pos)
    }
  }
  @lexer.overlay_spans(line, base, pos => self.inner.read_token(line, pos))
}

///|
pub fn tokenize(
  text : String,
  inner_only~ : Bool = false,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(inner_only~)
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
#alias(new, pending_deprecated="Use `InnerState(...)` instead")
pub fn InnerState::InnerState() -> InnerState {
  { close: None, }
}

///|
pub fn InnerState::copy(self : InnerState) -> InnerState {
  { ..self, }
}
