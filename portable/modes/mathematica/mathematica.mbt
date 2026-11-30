///|
priv enum Phase {
  Base
  Str
  Comment(Int32)
}

///|
pub struct State {
  priv mut phase : Phase
  // A bare underscore run emits one operator per editor callback. Remember
  // the lookup that ruled out a following pattern name for the entire run.
  priv mut bare_run : (String, Int32, Int32)?
}

///|
/// Start highlighting a Mathematica notebook or source file.
pub fn State::new() -> State {
  { phase: Base, bare_run: None, }
}

///|
fn State::string_token(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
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
  for i in pos.max(0)..<line.length() {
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
fn State::read(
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
  if pos >= 0 && pos < line.length() {
    let c = line[pos]
    if c == '"' {
      return self.string_token(line, pos + 1)
    }
    if c == '(' && line.get(pos + 1) == Some('*') {
      return self.comment_token(line, pos + 2, 1)
    }
  }
  // tokenBase calls next(), then backs up one before matching the literals.
  // next() leaves a cursor at or beyond the end unchanged.
  let raw = if pos >= line.length() { pos - 1 } else { pos }
  let from = if raw < 0 { (line.length() + raw).max(0) } else { raw }
  if from < line.length() {
    let (end, style) = literal(line, from)
    if end > from {
      return (raw + (end - from), style)
    }
  }
  let end = if raw < 0 {
    raw + 1
  } else if raw < line.length() {
    raw + width(line[raw])
  } else {
    raw
  }
  (end, Some("error"))
}

///|
/// Return the end of a matched literal, or the starting offset on a miss.
/// A bare run of underscores consists of individual operator callbacks.
fn literal(line : String, pos : Int32) -> (Int32, String?) {
  let c = line[pos]
  if c > 127 {
    return (pos, None)
  }
  if c == '_' {
    let end = @lexer.take_while(line, pos + 1, u => u == '_')
    if end < line.length() && is_name_start(line[end]) {
      let name_end = @lexer.take_while(line, end + 1, u => {
        is_name_start(u) || u is ('0'..<='9')
      })
      return (name_end, Some("variable-2"))
    }
    return (end, Some("operator"))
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
    (re"^[a-zA-Z$][a-zA-Z0-9$]*_+([a-zA-Z$][a-zA-Z0-9$]*)?" as s, after=_) =>
      (pos + s.length(), Some("variable-2"))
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
        | '`'
        | '\''
        | '^'
        | '?'
        | '!'
        | '%' => (pos + 1, Some("operator"))
        _ => (pos, None)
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
  self.bare_run = None
  let result : Array[@tokenizer.Span] = []
  for
    span in @tokenizer.spans(line, pos => {
      self.read(line, pos, @tokenizer.scalar_width)
    }) {
    if span.style == Some("operator") && span.end - span.start > 1 {
      for start in span.start..<span.end {
        result.push({ start, end: start + 1, style: span.style, })
      }
    } else {
      result.push(span)
    }
  }
  result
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

///|
pub fn State::copy(self : State) -> State {
  { phase: self.phase, bare_run: None, }
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  // Literal searches resolve negative host cursors relative to the end.
  let at = if pos < 0 { (line.length() + pos).max(0) } else { pos }
  if self.bare_run is Some((text, from, until)) {
    if self.phase is Base &&
      from <= at &&
      at < until &&
      physical_equal(text, line) {
      if at + 1 == until {
        self.bare_run = None
      }
      return (pos + 1, Some("operator"))
    }
    self.bare_run = None
  }
  let (end, style) = self.read(line, pos, _ => 1)
  if style == Some("operator") && end > pos && end - pos > 1 {
    self.bare_run = Some((line, at, at + (end - pos)))
    (pos + 1, style)
  } else {
    (end, style)
  }
}
