// CMake mode (port of mode/cmake/cmake.js).

///|
pub struct State {
  priv mut quote : UInt16?
}

///|
pub fn State::new() -> State {
  { quote: None, }
}

///|
fn variable_end(line : String, pos : Int32) -> Int32? {
  let start = if line.get(pos) == Some('{') { pos + 1 } else { pos }
  let end = @lexer.take_while(line, start, @lexer.ascii_word)
  guard end > start else { return None }
  Some(if line.get(end) == Some('}') { end + 1 } else { end })
}

///|
fn definition_end(line : String, pos : Int32) -> Int32? {
  let start = @tokenizer.whitespace_end(line, pos)
  let end = @lexer.take_while(line, start, @lexer.ascii_word)
  guard end > start else { return None }
  match line.get(end) {
    Some('(') => Some(end)
    Some(' ') if line.get(end + 1) == Some('(') => Some(end + 1)
    _ => None
  }
}

///|
fn State::read_string(
  self : State,
  line : String,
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
  input : @lexer.Input,
  pos : Int32,
) -> (Int32, String?) {
  let line = input.line
  let end = @tokenizer.whitespace_end(line, pos)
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
  let end = pos + (input.width)(c)
  if c == '$' {
    return match variable_end(line, end) {
      Some(close) => (close, Some("variable-2"))
      None => (end, Some("variable"))
    }
  }
  if self.quote is Some(q) {
    return self.read_string(line, pos, q)
  }
  // Upstream tests for a command after consuming its first character.
  if definition_end(line, end) is Some(close) {
    return (close, Some("def"))
  }
  match c {
    '#' => (line.length(), Some("comment"))
    '\'' | '"' => self.read_string(line, end, c)
    '(' | ')' => (end, Some("bracket"))
    '0'..<='9' =>
      (@lexer.take_while(line, end, u => u is ('0'..<='9')), Some("number"))
    _ =>
      (
        @lexer.take_while(line, end, u => @lexer.ascii_word(u) || u == '-'),
        None,
      )
  }
}

///|
/// Tokenize one source line. Reuse the state across lines for quoted strings.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.tokenize_line(line, (input, pos) => self.read_token(input, pos))
}

///|
/// Tokenize a CMake document. Spans use half-open UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
