// Fortran mode (port of mode/fortran/fortran.js).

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
fn State::read_string(
  self : State,
  line : String,
  pos : Int32,
  quote : UInt16,
) -> (Int32, String?) {
  let (end, continued) = @lexer.quoted_end(line, pos, quote)
  self.quote = if continued { Some(quote) } else { None }
  (end, Some("string"))
}

///|
fn operator_unit(c : UInt16) -> Bool {
  "+-*&=<>/:".contains_code_unit(c)
}

///|
fn dotted_operator_end(line : String, pos : Int32) -> Int32? {
  // Longest operator is .neqv. Check at most those six code units.
  for end in (pos + 3)..<(pos + 6).min(line.length()) {
    if line[end] != '.' {
      continue
    }
    return match line.clamped_view(start=pos + 1, end~).to_lower() {
      "and"
      | "or"
      | "eq"
      | "lt"
      | "le"
      | "gt"
      | "ge"
      | "ne"
      | "not"
      | "eqv"
      | "neqv" => Some(end + 1)
      _ => None
    }
  }
  None
}

///|
fn word_style(lower : String) -> String {
  if keywords.contains(lower) {
    "keyword"
  } else if builtins.contains(lower) || data_types.contains(lower) {
    "builtin"
  } else {
    "variable"
  }
}

///|
/// Read one token using the host's character width and token text.
pub fn State::read_token(
  self : State,
  input : @lexer.Input,
  pos : Int32,
) -> (Int32, String?) {
  let line = input.line
  let end = @tokenizer.whitespace_end(line, pos)
  if end > pos {
    return (end, None)
  }
  if self.quote is Some(q) {
    return self.read_string(line, pos, q)
  }
  guard line.get(pos) is Some(c) else {
    return (pos, Some(word_style((input.lowercase_word)(pos, pos))))
  }
  let end = pos + (input.width)(c)
  match c {
    '.' if dotted_operator_end(line, pos) is Some(close) =>
      (close, Some("operator"))
    '!' => (line.length(), Some("comment"))
    '"' | '\'' => self.read_string(line, end, c)
    '[' | ']' | '(' | ')' | ',' => (end, None)
    '0'..<='9' =>
      (
        @lexer.take_while(line, end, u => @lexer.ascii_word(u) || u == '.'),
        Some("number"),
      )
    _ if operator_unit(c) =>
      (@lexer.take_while(line, end, operator_unit), Some("operator"))
    _ => {
      let end = @lexer.take_while(line, end, u => {
        @lexer.ascii_word(u) || u == '$'
      })
      (end, Some(word_style((input.lowercase_word)(pos, end))))
    }
  }
}

///|
/// Tokenize one source line, keeping the state for strings with a trailing backslash.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.tokenize_line(line, (input, pos) => self.read_token(input, pos))
}

///|
/// Tokenize a Fortran document. Each span contains a style and half-open UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
