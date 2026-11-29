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
  // StringStream.match applies its pattern to string.slice(pos).
  let origin = if pos < 0 { (line.length() + pos).max(0) } else { pos }
  let start = @tokenizer.whitespace_end(line, origin)
  let end = @lexer.take_while(line, start, @lexer.ascii_word)
  guard end > start else { return None }
  match line.get(end) {
    Some('(') => Some(pos + (end - origin))
    Some(' ') if line.get(end + 1) == Some('(') =>
      Some(pos + (end - origin) + 1)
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
  let (c, end) = input.next(pos)
  if c == Some('$') {
    return match variable_end(line, end) {
      Some(close) => (close, Some("variable-2"))
      None => (end, Some("variable"))
    }
  }
  if self.quote is Some(q) {
    // At a multiplex boundary next() can stay at EOL. Upstream then backs up
    // one unit before resuming the quoted string.
    return self.read_string(line, if end == pos { pos - 1 } else { pos }, q)
  }
  // Upstream tests for a command after consuming its first character.
  if definition_end(line, end) is Some(close) {
    return (close, Some("def"))
  }
  match c {
    Some('#') => (line.length(), Some("comment"))
    Some('\'' | '"' as q) => self.read_string(line, end, q)
    Some('(' | ')') => (end, Some("bracket"))
    Some('0'..<='9') => (end, Some("number"))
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
