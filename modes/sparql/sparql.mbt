// SPARQL tokenization from CodeMirror 5.

///|
pub struct State {
  priv mut quote : UInt16?
}

///|
/// Start a SPARQL query.
pub fn State::new() -> State {
  { quote: None, }
}

///|
fn slice_index(pos : Int32, len : Int32) -> Int32 {
  if pos < 0 {
    (len + pos).max(0)
  } else {
    pos.min(len)
  }
}

///|
fn State::literal(
  self : State,
  line : String,
  pos : Int32,
  q : UInt16,
) -> (Int32, String?) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == q && !escaped {
      self.quote = None
      return (i + 1, Some("string"))
    }
    escaped = !escaped && c == '\\'
  }
  self.quote = Some(q)
  (line.length().max(pos), Some("string"))
}

///|
fn ascii_slice(line : String, from : Int32, limit : Int32) -> Bool {
  for i in from..<limit {
    if !@lexer.ascii_word(line[i]) {
      return false
    }
  }
  true
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  token_start : Int32,
  failed_until : Ref[Int32]?,
) -> (Int32, String?) {
  let len = line.length()
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if self.quote is Some(q) {
    return self.literal(line, pos, q)
  }
  let next = if pos < len { pos + 1 } else { pos }
  match ch {
    Some('$' | '?') => {
      if ch == Some('?') && line.get(next) is Some(c) && @tokenizer.is_space(c) {
        return (next, Some("operator"))
      }
      let end = if line.get(next) is Some(c) && variable_start(c) {
        @lexer.take_while(line, next + 1, variable_part)
      } else {
        next
      }
      return (end, Some("variable-2"))
    }
    Some('<') if !(line.get(next) is Some(c) &&
      (@tokenizer.is_space(c) || c == '=')) => {
      let end = @lexer.take_while(line, next, c => {
        !@tokenizer.is_space(c) && c != '>'
      })
      return (
        if line.get(end) == Some('>') {
          end + 1
        } else {
          end
        },
        Some("atom"),
      )
    }
    Some('"' | '\'' as q) => return self.literal(line, next, q)
    Some('{' | '}' | '(' | ')' | ',' | '.' | ';' | '[' | ']') =>
      return (next, Some("bracket"))
    Some('#') => return (len, Some("comment"))
    Some('*' | '+' | '-' | '<' | '>' | '=' | '&' | '|' | '^' | '/' | '!') =>
      return (next, Some("operator"))
    Some(':') => return (local_end(line, next), Some("atom"))
    Some('@') =>
      return (
        @lexer.take_while(line, next, c => {
          c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '-')
        }),
        Some("meta"),
      )
    Some('A'..<='Z' | 'a'..<='z') if prefix_end(line, next, failed_until)
      is Some(end) => return (local_end(line, end), Some("atom"))
    _ => ()
  }
  let end = if next >= 0 && next < len {
    @lexer.take_while(line, next, @lexer.ascii_word)
  } else {
    next
  }
  let from = slice_index(token_start, len)
  let limit = slice_index(end, len)
  // These anchored, case-insensitive patterns have ASCII alternatives and do
  // not use the Unicode flag. Keep non-ASCII case folds out of the vocabulary.
  if limit > from &&
    limit - from <= "encode_for_uri".length() &&
    ascii_slice(line, from, limit) {
    let word = line[from:limit].to_owned().to_lower()
    if ops.contains(word) {
      return (end, Some("builtin"))
    }
    if keywords.contains(word) {
      return (end, Some("keyword"))
    }
  }
  (end, Some("variable"))
}

///|
/// Tokenize one line, carrying quoted literals into the next line. Spans use
/// scalar-aligned UTF-16 offsets.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @sparql.State::new().tokenize_line("SELECT")[0].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let failed_until : Ref[Int32] = { val: -1, }
  @lexer.spans_from_code_units(line, pos => {
    self.read(line, pos, pos, Some(failed_until))
  })
}

///|
/// Highlight all lines of a SPARQL query.
///
/// ```mbt check
/// test {
///   assert_eq(@sparql.tokenize("SELECT\n?name")[1][0].style, Some("variable-2"))
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
