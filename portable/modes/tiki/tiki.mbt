///|
priv enum Phase {
  Text
  Block(String, String)
  Plugin
  Quoted(UInt16)
  Unquoted
}

///|
struct State {
  mut phase : Phase
}

///|
/// Start a Tiki wiki document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Text, }
}

///|
fn keyword_char(c : UInt16) -> Bool {
  !@tokenizer.is_space(c) && !(c is ('=' | '"' | '\'' | '/' | '?'))
}

///|
/// Literal string matching uses StringStream's substr semantics for a signed
/// cursor. Check code units directly to preserve the editor's raw offsets.
fn matches(line : String, pos : Int32, word : String) -> Bool {
  let at = if pos < 0 { (line.length() + pos).max(0) } else { pos }
  if word.length() > line.length() - at {
    return false
  }
  for i in 0..<word.length() {
    if line[at + i] != word[i] {
      return false
    }
  }
  true
}

///|
fn State::block(
  self : State,
  line : String,
  pos : Int32,
  style : String,
  close : String,
  multiline~ : Bool,
) -> (Int32, String?) {
  // substr clamps earlier negative positions to zero.
  if pos < -line.length() && matches(line, 0, close) {
    self.phase = Text
    return (pos + close.length(), Some(style))
  }
  for at in pos.max(-line.length())..<line.length() {
    if matches(line, at, close) {
      self.phase = Text
      return (at + close.length(), Some(style))
    }
  }
  self.phase = if multiline { Block(style, close) } else { Text }
  (pos.max(line.length()), Some(style))
}

///|
fn State::quoted(
  self : State,
  line : String,
  pos : Int32,
  quote : UInt16,
) -> (Int32, String?) {
  for i in pos.max(0)..<line.length() {
    if line[i] == quote {
      self.phase = Plugin
      return (i + 1, Some("string"))
    }
  }
  self.phase = Quoted(quote)
  (line.length().max(pos), Some("string"))
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  match self.phase {
    Text => ()
    Block(style, close) =>
      return self.block(line, pos, style, close, multiline=true)
    Quoted(q) => return self.quoted(line, pos, q)
    Unquoted => {
      for at in pos.max(-1)..<line.length() {
        if line.get(at) is Some(' ' | ',') ||
          line.get(at + 1) is Some(' ' | ')' | '}') {
          self.phase = Plugin
          return (at + 1, Some("string"))
        }
      }
      return (line.length().max(pos), Some("string"))
    }
    Plugin =>
      match ch {
        Some('}') => {
          self.phase = Text
          return (next, Some("tag"))
        }
        Some('(' | ')') => return (next, Some("bracket"))
        Some('=') => {
          let end = if line.get(next) == Some('>') { next + 1 } else { next }
          if !(line.get(end) is Some('"' | '\'')) {
            self.phase = Unquoted
          }
          return (end, Some("operator"))
        }
        Some('"' | '\'' as q) => return self.quoted(line, next, q)
        _ => {
          let end = if next >= 0 && next < line.length() {
            @lexer.take_while(line, next, keyword_char)
          } else {
            next
          }
          return (end, Some("keyword"))
        }
      }
  }
  let peek = line.get(next)
  match ch {
    Some('{') => {
      let first = if peek == Some('/') { next + 1 } else { next }
      let name = @tokenizer.whitespace_end(line, first)
      let end = @lexer.take_while(line, name, c => {
        keyword_char(c) && !(c is ('(' | '}'))
      })
      self.phase = Plugin
      (end, Some("tag"))
    }
    Some('_') if peek == Some('_') =>
      self.block(line, next + 1, "strong", "__", multiline=false)
    Some('\'') if peek == Some('\'') =>
      self.block(line, next + 1, "em", "''", multiline=false)
    Some('(') if peek == Some('(') =>
      self.block(line, next + 1, "variable-2", "))", multiline=false)
    Some('[') => self.block(line, next, "variable-3", "]", multiline=false)
    Some('|') if peek == Some('|') =>
      self.block(line, next + 1, "comment", "||", multiline=true)
    Some('-') if peek == Some('=') =>
      self.block(line, next + 1, "header string", "=-", multiline=false)
    Some('-') if peek == Some('-') =>
      self.block(line, next + 1, "error tw-deleted", "--", multiline=false)
    Some('=') if matches(line, next, "==") =>
      self.block(line, next + 2, "tw-underline", "===", multiline=false)
    Some(':') if peek == Some(':') =>
      self.block(line, next + 1, "comment", "::", multiline=true)
    Some('^') => self.block(line, next, "tw-box", "^", multiline=true)
    Some('~') if matches(line, next, "np~") =>
      self.block(line, next + 3, "meta", "~/np~", multiline=true)
    Some('!') if sol => (line.length(), Some("header string"))
    Some('*' | '#' | '+') if sol => (line.length(), Some("tw-listitem bracket"))
    _ => (next, None)
  }
}

///|
/// Highlight a Tiki line, retaining open plugins, attributes and multiline markup.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    self.read_code_unit(line, pos, pos == 0)
  })
}

///|
/// Highlight a Tiki document with line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
