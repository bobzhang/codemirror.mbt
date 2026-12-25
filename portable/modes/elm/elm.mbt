///|
priv enum Phase {
  // The editor's shallow state copies share the current nested-comment depth.
  Comment(Ref[Int32])
  Triple
  Glsl
}

///|
struct State {
  mut phase : Phase?
}

///|
/// Start an Elm source document outside literals and comments.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: None, }
}

///|
priv struct Escapes {
  mut single_done : Bool
  mut double_done : Bool
}

///|
fn operator(c : UInt16) -> Bool {
  c
  is ('-'
  | '&'
  | '*'
  | '+'
  | '.'
  | '\\'
  | '/'
  | '<'
  | '>'
  | '='
  | '?'
  | '^'
  | '|'
  | ':')
}

///|
fn decimal(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn number(line : String, start : Int32) -> Int32 {
  let mut pos = start + 1
  if line[start] == '0' {
    if line.get(pos) is Some('X' | 'x') {
      return @lexer.take_while(line, pos + 1, c => {
        c is ('0'..<='9' | 'A'..<='F' | 'a'..<='f')
      })
    }
  } else {
    pos = @lexer.take_while(line, pos, decimal)
  }
  if line.get(pos) == Some('.') {
    pos = @lexer.take_while(line, pos + 1, decimal)
  }
  if line.get(pos) is Some('e' | 'E') {
    pos += 1
    if line.get(pos) is Some('-' | '+') {
      pos += 1
    }
    pos = @lexer.take_while(line, pos, decimal)
  }
  pos
}

///|
fn quote(
  line : String,
  start : Int32,
  q : UInt16,
  cache : Escapes?,
) -> (Int32, String?) {
  // The original consumes every escaped quote on this line before looking for
  // the closing quote, including escapes beyond an earlier unescaped quote.
  let mut pos = start
  let search = match cache {
    Some(c) => if q == '\'' { !c.single_done } else { !c.double_done }
    None => true
  }
  if search {
    let escaped = if q == '\'' { "\\'" } else { "\\\"" }
    while line[pos:].find(escaped) is Some(i) {
      pos = pos + i + 2
    }
    if cache is Some(c) {
      if q == '\'' {
        c.single_done = true
      } else {
        c.double_done = true
      }
    }
  }
  match line[pos:].find_code_unit(q) {
    Some(i) => (pos + i + 1, Some("string"))
    None => (line.length(), Some("error"))
  }
}

///|
fn State::continued(
  self : State,
  line : String,
  pos : Int32,
  phase : Phase,
) -> (Int32, String?) {
  let len = line.length()
  match phase {
    Comment(depth) => {
      for i = pos.max(0); i < len; {
        if line[i] == '{' && line.get(i + 1) == Some('-') {
          depth.val += 1
          continue i + 2
        }
        if line[i] == '-' && line.get(i + 1) == Some('}') {
          depth.val -= 1
          if depth.val == 0 {
            self.phase = None
            return (i + 2, Some("comment"))
          }
          continue i + 2
        }
        continue i + 1
      }
      self.phase = if depth.val == 0 {
        None
      } else {
        Some(Comment(Ref(depth.val)))
      }
      (len.max(pos), Some("comment"))
    }
    Triple | Glsl => {
      let close = if phase is Triple { "\"\"\"" } else { "|]" }
      let tail = line[pos.clamp(min=0, max=len):]
      match tail.find(close) {
        Some(i) => {
          self.phase = None
          (tail.start_offset() + i + close.length(), Some("string"))
        }
        None => {
          self.phase = Some(phase)
          (len.max(pos), Some("string"))
        }
      }
    }
  }
}

///|
fn State::lex(
  self : State,
  line : String,
  pos : Int32,
  cache : Escapes?,
) -> (Int32, String?) {
  if self.phase is Some(phase) {
    return self.continued(line, pos, phase)
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  match line.get(pos) {
    Some(' ' | '\u000b' | '\u000c') =>
      (
        @lexer.take_while(line, next, c => c is (' ' | '\u000b' | '\u000c')),
        None,
      )
    Some('{') if line.get(next) == Some('-') =>
      self.continued(line, next + 1, Comment(Ref(1)))
    Some('[') if next <= line.length() - 5 &&
      line.unsafe_range_equal(start=next, "glsl|", other_start=0, len=5) =>
      self.continued(line, next + 5, Glsl)
    Some('(' | ')' | ',' | '[' | ']' | '{' | '}') => (next, Some("builtin"))
    Some('"') if line.get(next) == Some('"') =>
      if line.get(next + 1) == Some('"') {
        self.continued(line, next + 2, Triple)
      } else {
        (next + 1, Some("string"))
      }
    Some('"' | '\'' as q) => quote(line, next, q, cache)
    Some('A'..<='Z') =>
      (@lexer.take_while(line, next, @lexer.ascii_word), Some("variable-2"))
    Some('a'..<='z') =>
      (
        @lexer.take_while(line, next, @lexer.ascii_word),
        Some(if pos == 0 { "def" } else { "variable" }),
      )
    Some('0'..<='9') => (number(line, pos), Some("number"))
    Some('-') if line.get(next) == Some('-') => (line.length(), Some("comment"))
    Some(c) if operator(c) =>
      (@lexer.take_while(line, next, operator), Some("keyword"))
    Some('_') => (next, Some("keyword"))
    _ => (next, Some("error"))
  }
}

///|
fn index_at(line : String, i : Int32) -> Int32 {
  if i < 0 {
    (line.length() + i).max(0)
  } else {
    i.min(line.length())
  }
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  cache : Escapes?,
) -> (Int32, String?) {
  let (end, style) = self.lex(line, pos, cache)
  let a = index_at(line, start)
  let b = index_at(line, end)
  if b - a >= 2 &&
    b - a <= 8 &&
    line[a] is ('a'..<='z') &&
    line[b - 1] is ('a'..<='z') {
    match line[a:b] {
      "case"
      | "of"
      | "as"
      | "if"
      | "then"
      | "else"
      | "let"
      | "in"
      | "type"
      | "alias"
      | "module"
      | "where"
      | "import"
      | "exposing"
      | "port" => return (end, Some("keyword"))
      _ => ()
    }
  }
  (end, style)
}

///|
/// Tokenize a line while preserving nested comments, triple strings and GLSL.
/// Offsets use half-open UTF-16 code-unit ranges on whole Unicode scalars.
///
/// ```mbt check
/// test {
///   assert_eq(@elm.State::new().tokenize_line("module")[0].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let cache : Escapes = { single_done: false, double_done: false, }
  @lexer.spans_from_code_units(line, pos => {
    self.read(line, pos, pos, Some(cache))
  })
}

///|
/// Highlight an Elm document, preserving empty and trailing lines.
///
/// ```mbt check
/// test {
///   assert_eq(@elm.tokenize("module A\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the editor state, sharing the current nested comment's depth counter.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, }
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  self.read(line, pos, start, None)
}
