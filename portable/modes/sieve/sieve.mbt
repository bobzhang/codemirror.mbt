///|
priv enum Phase {
  Base
  BlockComment
  Quoted
  Text
}

///|
struct State {
  mut phase : Phase
  mut depth : Int32
}

///|
/// Start a new Sieve script.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Base, depth: 0, }
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  for i in pos.max(0)..<(line.length() - 1) {
    if line[i] == '*' && line[i + 1] == '/' {
      self.phase = Base
      return (i + 2, Some("comment"))
    }
  }
  self.phase = BlockComment
  (pos.max(line.length()), Some("comment"))
}

///|
fn State::quoted(self : State, line : String, pos : Int32) -> (Int32, String?) {
  let (end, continued) = @lexer.quoted_end(line, pos.max(0), '"')
  self.phase = if continued { Quoted } else { Base }
  (pos.max(end), Some("string"))
}

///|
/// StringStream.current() slices using the outer start and the inner cursor.
fn slice_offset(offset : Int32, length : Int32) -> Int32 {
  if offset < 0 {
    (length + offset).max(0)
  } else {
    offset.min(length)
  }
}

///|
fn State::word(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?) {
  let end = if pos >= 0 && pos < line.length() {
    @lexer.take_while(line, pos, @lexer.ascii_word)
  } else {
    pos
  }
  let hi = slice_offset(end, line.length())
  let lo = slice_offset(start, line.length()).min(hi)
  // Both bounds are in the line. Raw code units preserve embedded starts
  // inside a surrogate pair when comparing to these ASCII literals.
  match line.unsafe_view(start=lo, end=hi) {
    "text" if line.get(end) == Some(':') => {
      self.phase = Text
      (end + 1, Some("string"))
    }
    "if" | "elsif" | "else" | "stop" | "require" => (end, Some("keyword"))
    "true" | "false" | "not" => (end, Some("atom"))
    _ => (end, None)
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let unit = line.get(pos)
  if unit is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let next = match unit {
    Some(c) => pos + width(c)
    None if pos < 0 => pos + 1
    None => pos
  }
  match self.phase {
    BlockComment => return self.comment(line, pos)
    Quoted => return self.quoted(line, pos)
    Text => {
      if !sol {
        return (
          line.length(),
          Some(if unit == Some('#') { "comment" } else { "string" }),
        )
      }
      // The editor's next token would start on a low surrogate and consume
      // the rest of this text line as a string. Keep that style on every
      // following unit while letting a standalone span cover the whole scalar.
      if next - pos == 2 {
        return (line.length(), Some("string"))
      }
      if unit == Some('.') && next == line.length() {
        self.phase = Base
      }
      return (next, Some("string"))
    }
    Base => ()
  }
  match unit {
    Some('/') if line.get(next) == Some('*') => self.comment(line, next + 1)
    Some('#') => (line.length(), Some("comment"))
    Some('"') => self.quoted(line, next)
    Some('(' | '{' | ')' | '}' as bracket) => {
      // The upstream indent stack only reads its length. A parenthesis
      // contributes two levels to tolerate mismatched closing braces.
      let delta = match bracket {
        '(' => 2
        '{' => 1
        ')' => -2
        _ => -1
      }
      self.depth = (self.depth + delta).max(0)
      (next, None)
    }
    Some(',' | ';') => (next, None)
    Some('0'..<='9') => {
      let end = @lexer.take_while(line, next, c => c is ('0'..<='9'))
      if line.get(end) is Some('K' | 'k' | 'M' | 'm' | 'G' | 'g') {
        (end + 1, Some("number"))
      } else {
        (end, Some("number"))
      }
    }
    Some(':') =>
      (@lexer.take_while(line, next, @lexer.ascii_word), Some("operator"))
    _ => self.word(line, start, next)
  }
}

///|
/// Tokenize one line while retaining literal, comment, and nesting state.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos, pos == 0, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Return line-relative UTF-16 spans for a Sieve script.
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
  sol : Bool,
) -> (Int32, String?) {
  self.read_token(line, pos, start, sol, _ => 1)
}

///|
/// Indentation for the next line at the specified unit width.
pub fn State::indent(
  self : State,
  text_after : String,
  indent_unit : Int32,
) -> Int32 {
  let depth = self.depth - (if text_after.get(0) == Some('}') { 1 } else { 0 })
  depth.max(0) * indent_unit
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
