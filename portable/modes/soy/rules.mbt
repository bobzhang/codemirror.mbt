///|
priv enum Rule {
  ListOpen
  Map
  Record
  Callee
  Quote
  OpenParen
  Atom
  Hex
  Num
  Operator
  Var
  Word
  CommentEnd
  Quoted
  BlockComment
  TemplDef
  TemplRef
  Namespace
  Star
  CloseParen
  ParamType
  Gt
  LtComma
  In
  OpenComma
  For
  Colon
  ColonParen
  ImportAs
  TagClose
  Kind
  TagOpen
  Import
}

///|
struct Lookahead {
  mut line : String
  mut failed_attribute : (Bool, Int32, Int32)?
  mut comment_gap : (Int32, Int32)?
  mut boundary : (Bool, Int32, Int32)?
}

///|
/// Start a line, optionally reusing results for identical text from the same
/// stream. Keep the current buffer when a host replaces it with equal text.
#alias(new, pending_deprecated="Use `Lookahead(...)` instead")
pub fn Lookahead::Lookahead(line : String, reuse? : Lookahead) -> Lookahead {
  if reuse is Some(previous) &&
    previous.line.length() == line.length() &&
    physical_equal(previous.line, line) {
    previous.line = line
    return previous
  }
  { line, failed_attribute: None, comment_gap: None, boundary: None, }
}

///|
priv struct Stream {
  lookahead : Lookahead
  string : String
  start : Int32
  mut pos : Int32
  line_start : Int32
  slice : (Int32, Int32) -> String
}

///|
priv struct Match {
  text : String
  capture : String?
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn Stream::sol(self : Stream) -> Bool {
  self.pos == self.line_start
}

///|
fn Stream::peek_str(self : Stream) -> String {
  match self.string.get(self.pos) {
    Some(c) if c < 128 => c.to_int().to_char().unwrap().to_string()
    Some(_) => "\uFFFD"
    None => ""
  }
}

///|
fn Stream::peek(self : Stream) -> String? {
  let ch = self.peek_str()
  if ch == "" {
    None
  } else {
    Some(ch)
  }
}

///|
fn Stream::current(self : Stream) -> String {
  (self.slice)(self.start, self.pos)
}

///|
fn Stream::next(self : Stream) -> Unit {
  if self.pos < self.string.length() {
    self.pos += 1
  }
}

///|
fn Stream::skip_to_end(self : Stream) -> Unit {
  self.pos = self.string.length()
}

///|
fn at(line : String, pos : Int32, lit : String) -> Bool {
  pos >= 0 &&
  pos <= line.length() - lit.length() &&
  line.unsafe_range_equal(start=pos, lit, other_start=0, len=lit.length())
}

///|
fn Stream::match_str(self : Stream, s : String, consume~ : Bool = true) -> Bool {
  let from = slice_index(self.string, self.pos)
  if slice_index(self.string, self.pos + s.length()) - from == s.length() &&
    at(self.string, from, s) {
    if consume {
      self.pos += s.length()
    }
    true
  } else {
    false
  }
}

///|
fn Stream::eat(self : Stream, s : String) -> String? {
  if s.length() == 1 && self.string.get(self.pos) == Some(s[0]) {
    self.pos += 1
    Some(s)
  } else {
    None
  }
}

///|
fn is_word(line : String, pos : Int32) -> Bool {
  line.get(pos) is Some(c) && @lexer.ascii_word(c)
}

///|
fn terminator(c : UInt16) -> Bool {
  c is ('\r' | '\n' | '\u2028' | '\u2029')
}

///|
fn end_word(line : String, from : Int32) -> Int32 {
  @lexer.take_while(line, from, @lexer.ascii_word)
}

///|
fn simple(line : String, from : Int32, s : String) -> Int32? {
  if at(line, from, s) {
    Some(from + s.length())
  } else {
    None
  }
}

///|
fn keyword(line : String, from : Int32, s : String) -> Int32? {
  if at(line, from, s) && !is_word(line, from + s.length()) {
    Some(from + s.length())
  } else {
    None
  }
}

///|
fn number(line : String, from : Int32) -> Int32? {
  if !(line.get(from) is Some('-' | '.' | '0'..<='9')) {
    return None
  }
  lexmatch line[from:] with longest {
    (re"^-?(?:[0-9]*[.])?[0-9]+(?:e[0-9]*)?" as n, after=_) =>
      Some(from + n.length())
    _ => None
  }
}

///|
fn Rule::read(self : Rule, line : String, from : Int32) -> (Int32, Int32?)? {
  let c = line.get(from)
  let mut capture : Int32? = None
  let end : Int32? = match self {
    ListOpen => simple(line, from, "[")
    OpenParen => simple(line, from, "(")
    CloseParen => simple(line, from, ")")
    Star => simple(line, from, "*")
    Gt => simple(line, from, ">")
    Colon => simple(line, from, ":")
    LtComma => if c is Some('<' | ',') { Some(from + 1) } else { None }
    OpenComma => if c is Some('(' | ',') { Some(from + 1) } else { None }
    ColonParen => if c is Some(':' | ')') { Some(from + 1) } else { None }
    BlockComment => simple(line, from, "/*")
    Quote => if c is Some('"' | '\'') { Some(from + 1) } else { None }
    Map => if at(line, from, "map(") { Some(from + 3) } else { None }
    Record => if at(line, from, "record(") { Some(from + 6) } else { None }
    Callee | Word | ParamType | ImportAs => {
      let end = end_word(line, from)
      if end > from {
        match self {
          Callee if line.get(end) != Some('(') => None
          ImportAs => {
            let rest = @tokenizer.whitespace_end(line, end)
            if rest > end && keyword(line, rest, "as") is Some(_) {
              Some(end)
            } else {
              None
            }
          }
          _ => Some(end)
        }
      } else if self is ParamType && c == Some('?') {
        Some(from + 1)
      } else {
        None
      }
    }
    Atom =>
      match c {
        Some('n') => keyword(line, from, "null")
        Some('f') => keyword(line, from, "false")
        Some('t') => keyword(line, from, "true")
        _ => None
      }
    For => keyword(line, from, "for")
    In => keyword(line, from, "in")
    Import => keyword(line, from, "import")
    Hex => {
      if !at(line, from, "0x") {
        return None
      }
      let end = @lexer.take_while(line, from + 2, c => {
        c is ('a'..<='f' | 'A'..<='F' | '0'..<='9')
      })
      if end >= from + 4 {
        Some(end)
      } else {
        None
      }
    }
    Num => number(line, from)
    Operator =>
      match c {
        Some('|' | '+' | '-' | '*' | '/' | '%') => Some(from + 1)
        Some('=' | '!') if line.get(from + 1) == Some('=') => Some(from + 2)
        Some('?') if line.get(from + 1) == Some(':') => Some(from + 2)
        Some('<' | '>') =>
          Some(
            if line.get(from + 1) == Some('=') {
              from + 2
            } else {
              from + 1
            },
          )
        _ => None
      }
    Var => {
      if c != Some('$') || !is_word(line, from + 1) {
        return None
      }
      capture = Some(from + 1)
      Some(end_word(line, from + 1))
    }
    CommentEnd | Quoted => {
      let mut i = from
      while i < line.length() && !terminator(line[i]) {
        if self is CommentEnd && at(line, i, "*/") {
          break Some(i + 2)
        }
        if self is Quoted {
          if line[i] is ('"' | '\'') {
            capture = Some(i)
            break Some(i + 1)
          }
          if line[i] == '\\' && i + 1 < line.length() {
            capture = Some(i)
            break Some(i + 2)
          }
        }
        i += 1
      } nobreak {
        None
      }
    }
    Namespace | TemplDef => {
      let begin = if c == Some('.') { from + 1 } else { from }
      let end = @lexer.take_while(line, begin, c => {
        @lexer.ascii_word(c) || (self is Namespace && c == '.')
      })
      if end > begin {
        Some(end)
      } else if self is Namespace && c == Some('.') {
        Some(from + 1)
      } else {
        None
      }
    }
    TemplRef => {
      let mut start = from
      while start < line.length() {
        let begin = if line.get(start) == Some('.') { start + 1 } else { start }
        guard line.get(begin) is Some('a'..<='z' | 'A'..<='Z' | '_') else {
          break
        }
        let end = end_word(line, begin + 1)
        guard end > begin + 1 else { break }
        start = end
      }
      if start > from {
        Some(start)
      } else {
        None
      }
    }
    TagClose =>
      if at(line, from, "/}") {
        Some(from + 2)
      } else {
        simple(line, from, "}")
      }
    Kind => {
      if !at(line, from, "=\"") {
        return None
      }
      let begin = from + 2
      let end = @lexer.take_while(line, begin, c => c != '"')
      if end > begin {
        capture = Some(begin)
        Some(end)
      } else {
        None
      }
    }
    TagOpen => {
      if c != Some('{') {
        return None
      }
      let start = from + 1
      let begin = if line.get(start) is Some('/' | '@' | '\\') {
        start + 1
      } else {
        start
      }
      let word = end_word(line, begin)
      if word == begin {
        return None
      }
      let end = if line.get(word) == Some('?') { word + 1 } else { word }
      if end == line.length() ||
        (line.get(end) is Some(u) && (@tokenizer.is_space(u) || u == '}')) ||
        (line.get(end) == Some('/') && line.get(end + 1) is Some('/' | '*')) {
        capture = Some(start)
        Some(end)
      } else {
        None
      }
    }
  }
  end.map(i => (i, capture))
}

///|
fn Stream::matches(self : Stream, rule : Rule, consume~ : Bool = true) -> Bool {
  let from = slice_index(self.string, self.pos)
  if rule.read(self.string, from) is Some((end, _)) {
    if consume {
      self.pos += end - from
    }
    true
  } else {
    false
  }
}

///|
fn Stream::match_re(
  self : Stream,
  rule : Rule,
  consume~ : Bool = true,
) -> Match? {
  let from = slice_index(self.string, self.pos)
  guard rule.read(self.string, from) is Some((end, group)) else { return None }
  if consume {
    self.pos += end - from
  }
  Some({
    text: (self.slice)(from, end),
    capture: group.map(i => (self.slice)(i, end)),
  })
}

///|
fn each_param(line : String, f : (String) -> Unit) -> Unit {
  let mut i = 0
  while i < line.length() {
    if at(line, i, "@param") {
      let from = if line.get(i + 6) == Some('?') { i + 7 } else { i + 6 }
      let value = @tokenizer.whitespace_end(line, from)
      if value > from && value < line.length() {
        let end = @lexer.take_while(line, value, c => !@tokenizer.is_space(c))
        f(line[value:end].to_owned())
        i = end
        continue
      }
    }
    i += 1
  }
}

///|
fn boundary(line : String, from : Int32, literal : Bool) -> Int32 {
  if literal {
    return from +
      line
      .unsafe_view(start=from, end=line.length())
      .find("{/literal}")
      .unwrap_or(line.length() - from)
  }
  let mut i = from
  while i < line.length() {
    if line[i] == '{' || at(line, i, "/*") {
      return i
    }
    if @tokenizer.is_space(line[i]) {
      let end = @tokenizer.whitespace_end(line, i)
      if at(line, end, "//") {
        return i
      }
      i = end
    } else {
      i += 1
    }
  }
  line.length()
}

///|
priv enum IndentRule {
  LiteralAfter
  TemplateEnd
  Dedent
  Case
  SwitchEnd
}

///|
fn indent_test(rule : IndentRule, line : String) -> Bool {
  match rule {
    LiteralAfter => at(line, 0, "{/literal}")
    TemplateEnd => {
      let pos = @tokenizer.whitespace_end(line, 0)
      keyword(line, pos, "{/template") is Some(_) ||
      keyword(line, pos, "{/deltemplate") is Some(_)
    }
    Dedent =>
      at(line, 0, "{/") ||
      keyword(line, 0, "{fallbackmsg") is Some(_) ||
      keyword(line, 0, "{elseif") is Some(_) ||
      keyword(line, 0, "{else") is Some(_) ||
      keyword(line, 0, "{ifempty") is Some(_)
    Case =>
      keyword(line, 0, "{case") is Some(_) ||
      keyword(line, 0, "{default") is Some(_)
    SwitchEnd => keyword(line, 0, "{/switch") is Some(_)
  }
}
