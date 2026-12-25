///|
let keywords : Array[String] = [
  "allTags", "closeAll", "list", "newJournal", "newTiddler", "permaview", "saveChanges",
  "search", "slider", "tabs", "tag", "tagging", "tags", "tiddler", "timeline", "today",
  "version", "option", "with", "filter",
]

///|
priv enum Phase {
  Base
  Pair(UInt16, UInt16, String)
  Code(block~ : Bool)
  Macro
}

///|
struct State {
  mut phase : Phase
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Base, }
}

///|
fn offset(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn literal(line : String, at : Int32, text : String) -> Bool {
  if text.length() > line.length() - at {
    return false
  }
  for i in 0..<text.length() {
    if line[at + i] != text[i] {
      return false
    }
  }
  true
}

///|
fn whole(line : String, pos : Int32, text : String) -> Bool {
  line.length() - pos == text.length() && literal(line, pos, text)
}

///|
fn ascii_lower(c : UInt16) -> UInt16 {
  if c is ('A'..<='Z') {
    (c.to_int() + 32).to_uint16()
  } else {
    c
  }
}

///|
fn link_end(line : String, at : Int32) -> Int32 {
  let mut begin = at
  // The first h or f was consumed before the case-insensitive URL regexp.
  for protocol in ["ttps://", "ttp://", "tp://", "ile://"] {
    if protocol.length() > line.length() - at {
      continue
    }
    let found = for i in 0..<protocol.length() {
      if ascii_lower(line[at + i]) != protocol[i] {
        break false
      }
    } nobreak {
      true
    }
    if found {
      begin += protocol.length()
      break
    }
  }
  if begin == at {
    return at
  }
  let mut end = at
  for i in begin..<line.length() {
    let c = line[i]
    if @lexer.ascii_word(c) ||
      c is ('+' | '&' | '@' | '#' | '/' | '%' | '=' | '~' | '|' | '$') {
      end = i + 1
    } else if !(c is ('-' | '?' | '!' | ':' | ',' | '.' | ';')) {
      break
    }
  }
  end
}

///|
fn word_end(line : String, at : Int32) -> Int32 {
  if at < 0 || at >= line.length() {
    at
  } else {
    @lexer.take_while(line, at, c => @lexer.ascii_word(c) || c == '$')
  }
}

///|
fn State::pair(
  self : State,
  line : String,
  pos : Int32,
  a : UInt16,
  b : UInt16,
  style : String,
) -> (Int32, String?) {
  if pos < 0 {
    return (pos + 1, Some(style))
  }
  for i in pos..<line.length() {
    if line[i] == a && line.get(i + 1) == Some(b) {
      self.phase = Base
      return (i + 2, Some(style))
    }
  }
  (line.length().max(pos), Some(style))
}

///|
fn State::code(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  sol : Bool,
  block : Bool,
  inline_miss : Ref[Int32]?,
) -> (Int32, String?) {
  let at = offset(line, pos)
  if block {
    if at > offset(line, start) {
      return (pos, Some("comment"))
    }
    if sol && whole(line, at, "}}}") {
      self.phase = Base
      return (pos + 3, Some("comment"))
    }
  } else if !(inline_miss is Some(miss) && at < miss.val) {
    let mut i = at
    while i < line.length() {
      if line[i] is ('\n' | '\r' | '\u2028' | '\u2029') {
        break
      }
      if line[i] == '}' && literal(line, i, "}}}") {
        self.phase = Base
        return (pos + (i - at) + 3, Some("comment"))
      }
      i += 1
    }
    if inline_miss is Some(miss) {
      miss.val = i
    }
  }
  (if pos < line.length() { pos + 1 } else { pos }, Some("comment"))
}

///|
fn State::macro_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  let from = offset(line, start)
  if offset(line, pos) - from == 2 && literal(line, from, "<<") {
    return (pos, Some("macro"))
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  guard line.get(pos) is Some(c) else {
    self.phase = Base
    return (next, None)
  }
  if c == '>' && line.get(next) == Some('>') {
    self.phase = Base
    return (next + 1, Some("macro"))
  }
  let end = word_end(line, next)
  let len = end - from
  let matched = len > 0 &&
    len <= 11 &&
    line.get(from) is Some('A'..<='Z' | 'a'..<='z') &&
    keywords.contains(line.unsafe_view(start=from, end~).to_owned())
  (end, if matched { Some("keyword") } else { None })
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  line_start : Int32,
  inline_miss : Ref[Int32]?,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let sol = pos == line_start
  match self.phase {
    Pair(a, b, style) => return self.pair(line, pos, a, b, style)
    Code(block~) => return self.code(line, pos, start, sol, block, inline_miss)
    Macro => return self.macro_token(line, pos, start)
    Base => ()
  }
  if sol && ch is Some('{' | '/' | '*' | '<' | '-') {
    if whole(line, pos, "{{{") {
      self.phase = Code(block=true)
      return (pos + 3, Some("comment"))
    }
    if whole(line, pos, "<<<") {
      return (pos + 3, Some("quote"))
    }
    for text in ["/***", "***/", "//{{{", "//}}}", "<!--{{{-->", "<!--}}}-->"] {
      if whole(line, pos, text) {
        return (line.length(), Some("comment"))
      }
    }
    if ch == Some('-') &&
      line.length() - pos >= 4 &&
      @lexer.take_while(line, pos, c => c == '-') == line.length() {
      return (line.length(), Some("hr"))
    }
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  if sol {
    match ch {
      Some('!') => return (line.length(), Some("header"))
      Some('*' | '#' | ';' | ':' | '>' as c) =>
        return (
          @lexer.take_while(line, next, x => x == c),
          if c == '>' {
            Some("quote")
          } else {
            Some("comment")
          },
        )
      Some('|') => return (next, Some("header"))
      _ => ()
    }
  }
  let peek = line.get(next)
  if ch == Some('{') && literal(line, next, "{{") {
    self.phase = Code(block=false)
    return self.code(line, next + 2, start, false, false, inline_miss)
  }
  if ch is Some('h' | 'H' | 'f' | 'F') && peek is Some('t' | 'T' | 'i' | 'I') {
    let end = link_end(line, next)
    if end > next {
      return (end, Some("link"))
    }
  }
  match ch {
    Some('"') => return (next, Some("string"))
    Some('~') => return (next, Some("brace"))
    Some('[' | ']') if ch == peek => return (next + 1, Some("brace"))
    Some('@') =>
      return (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '-'),
        Some("link"),
      )
    Some('0'..<='9') =>
      return (
        @lexer.take_while(line, next, c => c is ('0'..<='9')),
        Some("number"),
      )
    Some('<') if peek == Some('<') => {
      self.phase = Macro
      return self.macro_token(line, next + 1, start)
    }
    Some('-') if peek == Some('-') && line.get(next + 1) == Some(' ') =>
      return (next + 1, Some("brace"))
    _ => ()
  }
  let pair : (UInt16, UInt16, String)? = match (ch, peek) {
    (Some('/'), Some('%')) => Some(('%', '/', "comment"))
    (Some('/'), Some('/')) => Some(('/', '/', "em"))
    (Some('_'), Some('_')) => Some(('_', '_', "underlined"))
    (Some('-'), Some('-')) => Some(('-', '-', "strikethrough"))
    (Some('\''), Some('\'')) => Some(('\'', '\'', "strong"))
    _ => None
  }
  if pair is Some((a, b, style)) {
    self.phase = Pair(a, b, style)
    return self.pair(line, next + 1, a, b, style)
  }
  (word_end(line, next), None)
}

///|
/// Highlight a TiddlyWiki line while retaining open markup, code or macros.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let miss : Ref[Int32] = { val: 0, }
  @lexer.spans_from_code_units(line, pos => {
    self.read(line, pos, pos, 0, Some(miss))
  })
}

///|
/// Highlight a TiddlyWiki document with scalar-aligned UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  origin : Int32,
) -> (Int32, String?) {
  self.read(line, pos, start, origin, None)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
