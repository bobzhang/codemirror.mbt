///|
struct State {
  mut quote : UInt16?
}

///|
/// Start a Turtle RDF document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { quote: None, }
}

///|
fn State::read_literal(
  self : State,
  line : String,
  pos : Int32,
  q : UInt16,
) -> (Int32, String?) {
  let (end, closed) = @rdf.literal(line, pos, q)
  self.quote = if closed { None } else { Some(q) }
  (end, Some("string"))
}

///|
fn operator(c : UInt16) -> Bool {
  c is ('*' | '+' | '-' | '<' | '>' | '=' | '&' | '|')
}

///|
fn directive(line : String, start : Int32, end : Int32) -> Bool {
  let from = @rdf.slice_index(start, line.length())
  let length = @rdf.slice_index(end, line.length()) - from
  let word = match length {
    1 => "a"
    5 => "@base"
    7 => "@prefix"
    _ => return false
  }
  for i in 0..<length {
    let c = line[from + i]
    if c != word[i] && !(c is ('A'..<='Z') && c + 32 == word[i]) {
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
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if self.quote is Some(q) {
    return self.read_literal(line, pos, q)
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  match ch {
    Some('<') if @rdf.iri(line, next) is Some(end) => (end, Some("atom"))
    Some('"' | '\'' as q) => self.read_literal(line, next, q)
    Some(c) if @rdf.punctuation(c) => (next, None)
    Some('#') => (line.length(), Some("comment"))
    Some(c) if operator(c) => (@lexer.take_while(line, next, operator), None)
    Some(':') => (next, Some("operator"))
    _ => {
      let end = if next >= 0 && next < line.length() {
        @lexer.take_while(line, next, @lexer.ascii_word)
      } else {
        next
      }
      let style = if line.get(end) == Some(':') {
        "variable-3"
      } else if directive(line, token_start, end) {
        "meta"
      } else if ch is Some('A'..<='Z') {
        "comment"
      } else {
        "keyword"
      }
      (end, Some(style))
    }
  }
}

///|
/// Read one source line, retaining open literals across line breaks. The
/// half-open UTF-16 offsets enclose complete Unicode scalars.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @turtle.State::new().tokenize_line("@prefix")[0].style,
///     Some("meta"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => self.read(line, pos, pos))
}

///|
/// Highlight all lines of a Turtle document, including blank lines.
///
/// ```mbt check
/// test {
///   assert_eq(@turtle.tokenize("<x>\r\n")[1], [])
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
