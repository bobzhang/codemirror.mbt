///|
priv enum Quote {
  Comment
  StringLiteral
  Symbol
}

///|
priv enum Phase {
  Main
  Quoted(Quote)
  Temporaries
}

///|
struct State {
  mut phase : Phase
  mut expect_variable : Bool
  mut bracket_depth : Int32
}

///|
/// Start highlighting a Smalltalk method.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Main, expect_variable: true, bracket_depth: 0, }
}

///|
fn is_operator(c : UInt16) -> Bool {
  match c {
    '+'
    | '-'
    | '/'
    | '\\'
    | '*'
    | '~'
    | '<'
    | '>'
    | '='
    | '@'
    | '%'
    | '|'
    | '&'
    | '?'
    | '!'
    | '.'
    | ','
    | ':'
    | ';'
    | '^' => true
    _ => false
  }
}

///|
fn is_bracket(c : UInt16) -> Bool {
  c is ('[' | ']' | '(' | ')' | '{' | '}')
}

///|
let keywords : ReadOnlyArray[String] = [
  "true", "false", "nil", "self", "super", "thisContext",
]

///|
fn has_keyword(line : String, start : Int32, end : Int32) -> Bool {
  // CodeMirror tests an unanchored expression against stream.current().
  let from = if start < 0 { (line.length() + start).max(0) } else { start }
  let text = line.clamped_view(start=from, end~)
  for keyword in keywords {
    if text.contains(keyword) {
      return true
    }
  }
  false
}

///|
fn State::read_quoted(
  self : State,
  line : String,
  pos : Int32,
  quote : Quote,
) -> (Int32, String?, Bool) {
  let (close, style, expect) : (UInt16, String, Bool) = match quote {
    Comment => ('"', "comment", true)
    StringLiteral => ('\'', "string", false)
    Symbol => ('\'', "string-2", false)
  }
  let end = if pos >= 0 && pos < line.length() {
    @lexer.take_while(line, pos, u => u != close)
  } else {
    pos
  }
  if line.get(end) == Some(close) {
    self.phase = Main
    (end + 1, Some(style), expect)
  } else {
    self.phase = Quoted(quote)
    (end, Some(style), expect)
  }
}

///|
fn State::read_main(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?, Bool) {
  guard line.get(pos) is Some(c) else {
    // StringStream.next advances a negative cursor towards the physical line.
    return (if pos < 0 { pos + 1 } else { pos }, None, self.expect_variable)
  }
  let next = pos + width(c)
  match c {
    '"' => self.read_quoted(line, next, Comment)
    '\'' => self.read_quoted(line, next, StringLiteral)
    '#' if line.get(next) == Some('\'') =>
      self.read_quoted(line, next + 1, Symbol)
    '#' => {
      let end = @lexer.take_while(line, next, u => {
        !@tokenizer.is_space(u) && u != '.' && !is_bracket(u)
      })
      (end, Some(if end == next { "meta" } else { "string-2" }), false)
    }
    '$' => {
      let end = if line.get(next) == Some('<') {
        let stop = @lexer.take_while(line, next + 1, u => {
          !@tokenizer.is_space(u) && u != '>'
        })
        if stop < line.length() {
          stop + 1
        } else {
          stop
        }
      } else if line.get(next) is Some(value) {
        next + width(value)
      } else {
        next
      }
      (end, Some("string-2"), false)
    }
    '|' if self.expect_variable => {
      self.phase = Temporaries
      (next, None, false)
    }
    _ if is_bracket(c) => {
      match c {
        '[' => self.bracket_depth += 1
        ']' => self.bracket_depth = (self.bracket_depth - 1).max(0)
        _ => ()
      }
      (next, Some("bracket"), c is ('[' | '(' | '{'))
    }
    _ if is_operator(c) =>
      (@lexer.take_while(line, next, is_operator), Some("operator"), c != ';')
    '0'..<='9' =>
      (@lexer.take_while(line, next, @lexer.ascii_word), Some("number"), false)
    _ if @lexer.ascii_word(c) => {
      let end = @lexer.take_while(line, next, @lexer.ascii_word)
      let style = if self.expect_variable {
        Some(if has_keyword(line, start, end) { "keyword" } else { "variable" })
      } else {
        None
      }
      (end, style, false)
    }
    _ => (next, None, self.expect_variable)
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let (end, style, expect) = match self.phase {
    Main => self.read_main(line, pos, start, width)
    Quoted(quote) => self.read_quoted(line, pos, quote)
    Temporaries if line.get(pos) == Some('|') => {
      self.phase = Main
      (pos + 1, None, true)
    }
    Temporaries => {
      let next = if pos < line.length() { pos + 1 } else { pos }
      let end = if next >= 0 && next < line.length() {
        @lexer.take_while(line, next, u => u != '|')
      } else {
        next
      }
      (end, Some("variable"), false)
    }
  }
  self.expect_variable = expect
  (end, style)
}

///|
/// Highlight one line, retaining open literals, comments, and temporary declarations.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Highlight a document using line-relative UTF-16 offsets.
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
) -> (Int32, String?) {
  self.read_token(line, pos, start, _ => 1)
}

///|
/// Relative bracket depth of the current expression.
pub fn State::depth(self : State) -> Int32 {
  self.bracket_depth
}

///|
/// Whether indentation should align an upcoming closing bracket.
pub fn State::closing_bracket(self : State, text_after : String) -> Bool {
  self.phase is Main && text_after.get(0) == Some(']')
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
