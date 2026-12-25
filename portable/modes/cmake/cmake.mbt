// CMake mode (port of mode/cmake/cmake.js).

///|
struct State {
  mut quote : UInt16?
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { quote: None, }
}

///|
fn variable_end(line : StringView, pos : Int32) -> Int32? {
  let start = if line.get(pos) == Some('{') { pos + 1 } else { pos }
  let end = @lexer.take_while_view(line, start, @lexer.ascii_word)
  guard end > start else { return None }
  Some(if line.get(end) == Some('}') { end + 1 } else { end })
}

///|
fn State::read_string(
  self : State,
  line : StringView,
  start : Int32,
  quote : UInt16,
) -> (Int32, String?) {
  self.quote = Some(quote)
  for i in start.max(0)..<line.length() {
    let c = line[i]
    if c == quote {
      self.quote = None
      return (i + 1, Some("string"))
    }
    if c == '$' && quote == '"' && (i == start || line.get(i - 1) != Some('\\')) {
      return (i, Some("string"))
    }
  }
  (line.length().max(start), Some("string"))
}

///|
fn State::read_token(
  self : State,
  line : StringView,
  width : (UInt16) -> Int32,
  pos : Int32,
) -> (Int32, String?) {
  if pos < 0 {
    // next() returns the empty charAt and advances by one. Regex matches use
    // a sliced suffix, while eatWhile tests the actual signed position.
    if self.quote is Some(q) {
      return self.read_string(line, pos, q)
    }
    let next = pos + 1
    let from = if next < 0 { (line.length() + next).max(0) } else { next }
    let word = @lexer.take_while_view(line, from, @tokenizer.is_space)
    let end = @lexer.take_while_view(line, word, @lexer.ascii_word)
    if end > word {
      if line.get(end) == Some('(') {
        return (next + (end - from), Some("def"))
      }
      if line.get(end) == Some(' ') && line.get(end + 1) == Some('(') {
        return (next + (end - from) + 1, Some("def"))
      }
    }
    return (
      if next < 0 {
        next
      } else {
        @lexer.take_while_view(line, next, c => @lexer.ascii_word(c) || c == '-')
      },
      None,
    )
  }
  let end = @lexer.take_while_view(line, pos, @tokenizer.is_space)
  if end > pos {
    return (end, None)
  }
  guard line.get(pos) is Some(c) else {
    // A multiplex delimiter can truncate the line at the current position.
    // Upstream next() stays at EOL, then backUp(1) resumes the quoted string.
    return match self.quote {
      Some(q) => self.read_string(line, pos - 1, q)
      None => (pos, None)
    }
  }
  let end = pos + width(c)
  if c == '$' {
    return match variable_end(line, end) {
      Some(close) => (close, Some("variable-2"))
      None => (end, Some("variable"))
    }
  }
  if self.quote is Some(q) {
    return self.read_string(line, pos, q)
  }
  match c {
    '#' => (line.length(), Some("comment"))
    '\'' | '"' => self.read_string(line, end, c)
    '(' | ')' => (end, Some("bracket"))
    '0'..<='9' =>
      (
        @lexer.take_while_view(line, end, u => u is ('0'..<='9')),
        Some("number"),
      )
    'a'..<='z' | 'A'..<='Z' | '_' => {
      let name_end = @lexer.take_while_view(line, end, @lexer.ascii_word)
      let args = @lexer.take_while_view(line, name_end, u => {
        u == ' ' || u == '\t'
      })
      if line.get(args) == Some('(') {
        (args, Some("def"))
      } else {
        (name_end, None)
      }
    }
    _ => (end, None)
  }
}

///|
/// Tokenize one source line. Reuse the state across lines for quoted strings.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, @tokenizer.scalar_width, pos)
  }).collect()
}

///|
/// Tokenize a CMake document. Spans use half-open UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Advance exactly one CMake editor token. An enclosing language may skip
/// positions on this line (for example, to consume its own interpolation).
pub fn State::raw_line_reader(
  self : State,
  line : @tokenizer.Line,
) -> (Int32, Int32) -> (Int32, String?) {
  @lexer.absolute_line_reader(line, (text, _) => {
    (_, pos) => self.read_token(text, _ => 1, pos)
  })
}

///|
/// Advance one token from a raw UTF-16 offset.
pub fn State::read_code_unit(
  self : State,
  line : StringView,
  pos : Int32,
) -> (Int32, String?) {
  self.read_token(line, _ => 1, pos)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
