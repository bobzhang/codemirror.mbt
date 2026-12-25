// Brainfuck mode (port of mode/brainfuck/brainfuck.js).

///|
/// Fork the scanner at its current token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one token using the editor's UTF-16 code-unit cursor.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  sol~ : Bool,
) -> (Int32, String?) {
  self.read_token(line, pos, sol, _ => 1)
}

///|
struct State {
  mut comment_line : Bool
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { comment_line: false, }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  // Upstream consumes whitespace before checking sol or clearing a comment at eol.
  let end = @tokenizer.whitespace_end(line, pos)
  if end > pos {
    return (end, None)
  }
  if sol {
    self.comment_line = false
  }
  guard line.get(pos) is Some(c) else {
    self.comment_line = false
    return (pos, Some("comment"))
  }
  let end = pos + width(c)
  if !self.comment_line {
    match c {
      '[' | ']' => return (end, Some("bracket"))
      '+' | '-' => return (end, Some("keyword"))
      '<' | '>' => return (end, Some("atom"))
      '.' | ',' => return (end, Some("def"))
      _ => ()
    }
  }
  self.comment_line = end < line.length()
  (end, Some("comment"))
}

///|
/// Tokenize one line and keep the upstream comment state for subsequent lines.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos == 0, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Tokenize a Brainfuck document into styled UTF-16 spans, one array per line.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
