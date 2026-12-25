///|
priv enum Phase {
  Formula
  Quoted(UInt16)
  CharacterClass
}

///|
struct State {
  mut phase : Phase
}

///|
/// Begin a formula outside a quoted string or character class.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Formula, }
}

///|
/// StringStream's regular expressions match against string.slice(pos).
fn suffix_start(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn State::quoted(
  self : State,
  line : String,
  start : Int32,
  quote : UInt16,
) -> (Int32, String?) {
  let mut pos = start
  // At a negative raw editor position, peek() is empty while regexes still
  // see a suffix of the line. Match one upstream string chunk at a time.
  while pos < 0 && pos < line.length() {
    let from = suffix_start(line, pos)
    let end = @lexer.take_while(line, (from + 1).min(line.length()), c => {
      !(c is ('\\' | '"' | '\''))
    })
    pos += (end - from).max(1)
  }
  while pos < line.length() {
    let c = line[pos]
    pos += 1
    if c == quote {
      self.phase = Formula
      break
    }
    if c == '\\' && pos < line.length() {
      pos += 1
    }
  }
  (pos, Some("string"))
}

///|
fn State::character_class(
  self : State,
  line : String,
  start : Int32,
) -> (Int32, String?) {
  let mut pos = start
  while pos < line.length() {
    let from = suffix_start(line, pos)
    let end = @lexer.take_while(line, from, c => !(c is (']' | '\\')))
    if end > from {
      pos += end - from
    } else if line.get(from) == Some('\\') &&
      line.get(from + 1) is Some(c) &&
      !(c is ('\r' | '\n' | '\u{2028}' | '\u{2029}')) {
      pos += 2
    } else {
      self.phase = Formula
      break
    }
  }
  (pos, Some("operator"))
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  match self.phase {
    Quoted(quote) => return self.quoted(line, pos, quote)
    CharacterClass => return self.character_class(line, pos)
    Formula => ()
  }
  let peek = line.get(pos)
  match peek {
    Some('"' | '\'' as quote) => {
      self.phase = Quoted(quote)
      return self.quoted(line, pos + 1, quote)
    }
    Some('[') => {
      self.phase = CharacterClass
      return (pos + 1, Some("bracket"))
    }
    Some(':') => return (pos + 1, Some("operator"))
    Some('\\') => {
      let end = @lexer.take_while(line, pos + 1, c => c is ('a'..<='z'))
      return (end, Some(if end > pos + 1 { "string-2" } else { "atom" }))
    }
    Some('.' | ',' | ';' | '*' | '-' | '+' | '^' | '<' | '/' | '=') =>
      return (pos + 1, Some("atom"))
    Some('$') => return (pos + 1, Some("builtin"))
    _ => ()
  }
  let from = suffix_start(line, pos)
  match line.get(from) {
    Some('0'..<='9') => {
      let digits = @lexer.take_while(line, from, c => c is ('0'..<='9'))
      let after = pos + (digits - from)
      let word = suffix_start(line, after)
      let end = @lexer.take_while(line, word, @lexer.ascii_word)
      return (
        after + (end - word),
        Some(if end > word { "error" } else { "number" }),
      )
    }
    Some('a'..<='z' | 'A'..<='Z' | '_') => {
      let end = pos + (@lexer.take_while(line, from, @lexer.ascii_word) - from)
      let call = line.get(suffix_start(line, end)) is Some('(' | '.')
      return (end, Some(if call { "keyword" } else { "variable-2" }))
    }
    _ => ()
  }
  match peek {
    Some(']' | '(' | ')' | '{' | '}') => (pos + 1, Some("bracket"))
    Some(c) if @tokenizer.is_space(c) =>
      (@tokenizer.whitespace_end(line, pos), None)
    Some(c) => (pos + width(c), None)
    None => (if pos < line.length() { pos + 1 } else { pos }, None)
  }
}

///|
/// Highlight a line of a formula. A quoted string or bracket class may
/// continue on the next line.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @spreadsheet.State::new().tokenize_line("SUM(A1)")[0].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    let (end, style) = self.read_token(line, pos, @tokenizer.scalar_width)
    // The editor emits an empty callback when a class ends at the cursor.
    // The next call is in formula state and consumes the delimiter.
    if end == pos {
      self.read_token(line, pos, @tokenizer.scalar_width)
    } else {
      (end, style)
    }
  }).collect()
}

///|
/// Return the UTF-16 spans of each source line.
///
/// ```mbt check
/// test {
///   assert_eq(@spreadsheet.tokenize("=1\r\n").length(), 2)
/// }
/// ```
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
) -> (Int32, String?) {
  self.read_token(line, pos, _ => 1)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
