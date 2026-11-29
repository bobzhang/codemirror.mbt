///|
priv enum Phase {
  Base
  Str
  Comment(Int32)
}

///|
pub struct State {
  priv mut phase : Phase
}

///|
/// Start highlighting a Mathematica notebook or source file.
pub fn State::new() -> State {
  { phase: Base, }
}

///|
fn State::string_token(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let mut escaped = false
  for i in pos..<line.length() {
    let c = line[i]
    if c == '"' && !escaped {
      self.phase = Base
      return (i + 1, Some("string"))
    }
    escaped = !escaped && c == '\\'
  }
  self.phase = Str
  (line.length().max(pos), Some("string"))
}

///|
fn State::comment_token(
  self : State,
  line : String,
  pos : Int32,
  level : Int32,
) -> (Int32, String?) {
  let mut depth = level
  let mut prev : UInt16 = 0
  for i in pos..<line.length() {
    let c = line[i]
    match (prev, c) {
      ('(', '*') => depth += 1
      ('*', ')') => {
        depth -= 1
        if depth == 0 {
          self.phase = Base
          return (i + 1, Some("comment"))
        }
      }
      _ => ()
    }
    prev = c
  }
  self.phase = Comment(depth)
  (line.length().max(pos), Some("comment"))
}

///|
fn is_name_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '$')
}

///|
/// A named pattern, e.g. n : {_Integer}, consumes the remainder of its line.
fn named_pattern_end(line : String, pos : Int32) -> Int32? {
  let name = @lexer.take_while(line, pos + 1, u => {
    is_name_start(u) || u is ('0'..<='9')
  })
  let colon = @tokenizer.whitespace_end(line, name)
  guard line.get(colon) == Some(':') && line.get(colon + 1) is Some(c) else {
    return None
  }
  if c
    is (':'
    | '='
    | '>'
    | '~'
    | '@'
    | '^'
    | '&'
    | '*'
    | ')'
    | '['
    | ']'
    | '\''
    | '?'
    | ','
    | '|') {
    return None
  }
  Some(
    @lexer.take_while(line, colon + 2, u => {
      !(u is ('\r' | '\n' | '\u{2028}' | '\u{2029}'))
    }),
  )
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.phase {
    Str => return self.string_token(line, pos)
    Comment(depth) => return self.comment_token(line, pos, depth)
    Base => ()
  }
  guard line.get(pos) is Some(c) else { return (pos, Some("error")) }
  if c == '"' {
    return self.string_token(line, pos + 1)
  }
  if c == '(' && line.get(pos + 1) == Some('*') {
    return self.comment_token(line, pos + 2, 1)
  }
  // All non-ASCII tokens outside a comment or a string are errors.
  if c > 127 {
    return (pos + width(c), Some("error"))
  }
  if is_name_start(c) && named_pattern_end(line, pos) is Some(end) {
    return (end, Some("variable-2"))
  }
  lexmatch line[pos:] {
    (
      re"^[0-9]+\^\^([.][A-Za-z0-9_]+|[A-Za-z0-9_]+[.][A-Za-z0-9_]*|[A-Za-z0-9_]+)(`(`?([.][0-9]+|[0-9]+[.][0-9]*|[0-9]+))?)?(\*\^[+\-]?[0-9]+)?" as n,
      after=_,
    ) => (pos + n.length(), Some("number"))
    (
      re"^([.][0-9]+|[0-9]+[.][0-9]*|[0-9]+)(`(`?([.][0-9]+|[0-9]+[.][0-9]*|[0-9]+))?)?(\*\^[+\-]?[0-9]+)?" as n,
      after=_,
    ) => (pos + n.length(), Some("number"))
    (re"^(In|Out)\[[0-9]*\]" as s, after=_) => (pos + s.length(), Some("atom"))
    (re"^[a-zA-Z$][a-zA-Z0-9$]*(`[a-zA-Z0-9$]+)*::usage" as s, after=_) =>
      (pos + s.length(), Some("meta"))
    (
      re"^[a-zA-Z$][a-zA-Z0-9$]*(`[a-zA-Z0-9$]+)*::[a-zA-Z$][a-zA-Z0-9$]*:?" as s,
      after=_,
    ) => (pos + s.length(), Some("string-2"))
    (
      re"^([a-zA-Z$][a-zA-Z0-9$]*_+([a-zA-Z$][a-zA-Z0-9$]*)?|_+[a-zA-Z$][a-zA-Z0-9$]*)" as s,
      after=_,
    ) => (pos + s.length(), Some("variable-2"))
    (re"^\\\[[a-zA-Z$][a-zA-Z0-9$]*\]" as s, after=_) =>
      (pos + s.length(), Some("variable-3"))
    (re"^#[a-zA-Z$][a-zA-Z0-9$]*|^#+[0-9]?" as s, after=_) =>
      (pos + s.length(), Some("variable-2"))
    (re"^`?[a-zA-Z$][a-zA-Z0-9$]*(`[a-zA-Z$][a-zA-Z0-9$]*)*`?" as s, after=_) =>
      (pos + s.length(), Some("keyword"))
    _ =>
      match c {
        '[' | ']' | '(' | ')' | '{' | '}' => (pos + 1, Some("bracket"))
        '\\'
        | '+'
        | '-'
        | '*'
        | '/'
        | ','
        | ';'
        | '.'
        | ':'
        | '@'
        | '~'
        | '='
        | '>'
        | '<'
        | '&'
        | '|'
        | '_'
        | '`'
        | '\''
        | '^'
        | '?'
        | '!'
        | '%' => (pos + 1, Some("operator"))
        _ => (pos + 1, Some("error"))
      }
  }
}

///|
/// Highlight one line, carrying quoted strings and nested comments forward.
///
/// ```mbt check
/// test {
///   let s = @mathematica.State::new()
///   assert_eq(s.tokenize_line("Out[1]")[0].style, Some("atom"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Return one array of UTF-16 spans per source line.
///
/// ```mbt check
/// test {
///   assert_eq(@mathematica.tokenize("x\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
