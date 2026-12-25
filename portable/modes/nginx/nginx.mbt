///|
let word_styles : Map[String, String] = {
  let styles = Map([])
  for
    (words, style) in [
      (keywords_important_str, "string-2"),
      (keywords_block_str, "variable-2"),
      (keywords_str, "keyword"),
    ] {
    for word in words.split(" ") {
      styles[word.to_owned()] = style
    }
  }
  styles
}

///|
let max_word_length : Int32 = word_styles
  .keys()
  .fold(init=0, (n, word) => n.max(word.length()))

///|
priv enum Phase {
  Base
  Quoted(UInt16)
  Comment(String)
}

///|
priv enum Context {
  Block
  Rule
  Media
  MediaBlock
}

///|
struct State {
  mut phase : Phase
  stack : Array[Context]
}

///|
/// Start highlighting an NGINX configuration.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Base, stack: [], }
}

///|
fn meta_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('\\' | '-')
}

///|
fn scan(line : String, pos : Int32, accept : (UInt16) -> Bool) -> Int32 {
  if pos < 0 || pos >= line.length() {
    pos
  } else {
    @lexer.take_while(line, pos, accept)
  }
}

///|
fn current(line : String, start : Int32, end : Int32) -> StringView {
  fn bound(i) {
    if i < 0 {
      (line.length() + i).max(0)
    } else {
      i.min(line.length())
    }
  }
  let hi = bound(end)
  line.unsafe_view(start=bound(start).min(hi), end=hi)
}

///|
fn State::comment(
  self : State,
  line : String,
  pos : Int32,
  close : String,
) -> (Int32, String?, StringView) {
  let text = line.clamped_view(start=pos)
  if text.find(close) is Some(offset) {
    self.phase = Base
    (text.start_offset() + offset + close.length(), Some("comment"), "comment")
  } else {
    self.phase = Comment(close)
    (pos.max(line.length()), Some("comment"), "comment")
  }
}

///|
fn State::quoted(
  self : State,
  line : String,
  pos : Int32,
  quote : UInt16,
) -> (Int32, String?, StringView) {
  let (end, continued) = @lexer.quoted_end(line, pos.max(0), quote)
  self.phase = if continued { Quoted(quote) } else { Base }
  (end.max(pos), Some("string"), "")
}

///|
fn State::base_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?, StringView) {
  // The NGINX mode first tries its directive table. For an unknown word it
  // consumes the following unit in the same token and classifies that unit.
  let at = scan(line, pos, u => @lexer.ascii_word(u) || u == '$')
  let word = current(line, start, at)
  if word.length() <= max_word_length &&
    word_styles.get(word.to_owned()) is Some(style) {
    return (at, Some(style), "")
  }
  let next = if at < line.length() { at + 1 } else { at }
  match line.get(at) {
    Some('@') => {
      let end = scan(line, next, meta_char)
      (end, Some("meta"), current(line, start, end))
    }
    Some('/') if line.get(next) == Some('*') =>
      self.comment(line, next + 1, "*/")
    Some('<') if line.get(next) == Some('!') =>
      self.comment(line, next + 1, "-->")
    Some('=') => (next, None, "")
    Some('~' | '|') if line.get(next) == Some('=') => (next + 1, None, "")
    Some('"' | '\'' as quote) => self.quoted(line, next, quote)
    Some('#') => (line.length(), Some("comment"), "comment")
    Some('!') => {
      let space = @tokenizer.whitespace_end(line, next)
      (scan(line, space, @lexer.ascii_word), Some("keyword"), "")
    }
    Some('0'..<='9') =>
      (
        scan(line, next, u => @lexer.ascii_word(u) || u is ('.' | '%')),
        Some("number"),
        "",
      )
    Some('{' | '}' | ';') => (next, None, line.unsafe_view(start=at, end=next))
    Some(',' | '.' | '+' | '>' | '*' | '/' | ':' | '[' | ']') =>
      (next, None, "")
    _ => (scan(line, next, meta_char), Some("variable"), "")
  }
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let (end, raw, kind) = match self.phase {
    Base => self.base_token(line, pos, start)
    Quoted(quote) => self.quoted(line, pos, quote)
    Comment(close) => self.comment(line, pos, close)
  }
  let context = self.stack.last()
  let style = if kind == "hash" && context is Some(Rule) {
    Some("atom")
  } else if raw == Some("variable") {
    match context {
      Some(Rule) => Some("number")
      None | Some(MediaBlock) => Some("tag")
      _ => raw
    }
  } else {
    raw
  }
  if context is Some(Rule) && kind is ("{" | "}" | ";") {
    ignore(self.stack.pop())
  }
  match kind {
    "{" =>
      if context is Some(Media) {
        self.stack[self.stack.length() - 1] = MediaBlock
      } else {
        self.stack.push(Block)
      }
    "}" => ignore(self.stack.pop())
    "@media" => self.stack.push(Media)
    _ =>
      if context is Some(Block) && kind != "comment" {
        self.stack.push(Rule)
      }
  }
  (end, style)
}

///|
/// Highlight one line. A raw token boundary can split a surrogate pair and
/// advance the rule stack. Run both transitions, assigning the complete scalar
/// the style of its first code unit.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => self.read_token(line, pos, pos))
}

///|
/// Return line-relative UTF-16 spans for a complete configuration.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, stack: self.stack.copy(), }
}

///|
pub fn State::indent_depth(self : State, text_after : String) -> Int32 {
  let depth = self.stack.length()
  if text_after.get(0) == Some('}') {
    depth - (if self.stack.last() is Some(Rule) { 2 } else { 1 })
  } else {
    depth
  }
}
