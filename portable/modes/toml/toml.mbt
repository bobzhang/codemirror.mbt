///|
struct State {
  mut quote : UInt16?
  mut lhs : Bool
  mut array_depth : Int32
}

///|
/// Start highlighting a TOML document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { quote: None, lhs: true, array_depth: 0, }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  line_start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let mut cursor = pos
  if self.quote is None && line.get(pos) is Some('"' | '\'' as quote) {
    self.quote = Some(quote)
    cursor += 1
  }
  // CodeMirror checks sol after consuming an opening quote.
  if cursor == line_start && self.array_depth == 0 {
    self.lhs = true
  }
  if self.quote is Some(quote) {
    cursor = cursor.max(0)
    while cursor < line.length() {
      let c = line[cursor]
      cursor += 1
      if c == quote {
        self.quote = None
        break
      }
      if c == '\\' && cursor < line.length() {
        cursor += 1
      }
    }
    return (cursor, Some(if self.lhs { "property string" } else { "string" }))
  }
  guard line.get(pos) is Some(c) else { return (pos, None) }
  if self.array_depth > 0 && c == ']' {
    self.array_depth -= 1
    return (pos + 1, Some("bracket"))
  }
  if self.lhs && c == '[' && line[pos + 1:].find_code_unit(']') is Some(offset) {
    let close = pos + 1 + offset
    let end = if line.get(close + 1) == Some(']') {
      close + 2
    } else {
      close + 1
    }
    return (end, Some("atom"))
  }
  if c == '#' {
    return (line.length(), Some("comment"))
  }
  if @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if self.lhs {
    if c == '=' {
      self.lhs = false
      return (pos + 1, None)
    }
    return (
      @lexer.take_while(line, pos, u => u != '=' && u != ' '),
      Some("property"),
    )
  }
  if c == '[' {
    self.array_depth += 1
    return (pos + 1, Some("bracket"))
  }
  if c is ('0'..<='9' | '-' | 't' | 'f') {
    lexmatch line[pos:] with longest {
      (re"^[0-9]{4}[0-9.:T\-]*Z|^true|^false" as atom, after=_) =>
        return (pos + atom.length(), Some("atom"))
      (re"^-?[0-9]+([.][0-9]+)?" as number, after=_) =>
        return (pos + number.length(), Some("number"))
      _ => ()
    }
  }
  (pos + width(c), None)
}

///|
/// Highlight one line, keeping nested array and string state for the next line.
///
/// ```mbt check
/// test {
///   let state = @toml.State::new()
///   assert_eq(state.tokenize_line("a = [")[4].style, Some("bracket"))
///   assert_eq(state.tokenize_line("true]")[0].style, Some("atom"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, 0, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Tokenize a TOML document into line-relative UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@toml.tokenize("[[items]]\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Advance one token with the editor's virtual line start and UTF-16 offsets.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  line_start : Int32,
) -> (Int32, String?) {
  self.read_token(line, pos, line_start, _ => 1)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
