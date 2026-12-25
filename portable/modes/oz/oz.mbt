///|
let middle : Array[String] = [
  "in", "then", "else", "of", "elseof", "elsecase", "elseif", "catch", "finally",
  "with", "require", "prepare", "import", "export", "define", "do",
]

///|
let atoms : Set[String] = Set::from_array(["true", "false", "nil", "unit"])

///|
let common : Set[String] = Set::from_array([
  "andthen", "at", "attr", "declare", "feat", "from", "lex", "mod", "div", "mode",
  "orelse", "parser", "prod", "prop", "scanner", "self", "syn", "token",
])

///|
let opening : Set[String] = Set::from_array([
  "local", "proc", "fun", "case", "class", "if", "cond", "or", "dis", "choice", "not",
  "thread", "try", "raise", "lock", "for", "suchthat", "meth", "functor",
])

///|
let middle_set : Set[String] = Set::from_array(middle)

///|
let compound : Array[String] = [
  ":::", "...", "=<:", ">=:", "<-", ":=", "=<", ">=", "<=", "<:", ">:", "=:", "\\=",
  "!!", "==", "::",
]

///|
priv enum Phase {
  Base
  ClassName
  MethodName
  FunctionBrace
  FunctionName
  Comment
  Quoted(UInt16)
}

///|
struct State {
  indent_unit : Int32
  mut depth : Int32
  mut phase : Phase
}

///|
/// Start an Oz source document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  { indent_unit, depth: 0, phase: Base, }
}

///|
fn offset(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn number_end(line : String, pos : Int32) -> Int32 {
  let first = if line[pos] == '~' { pos + 1 } else { pos }
  let next = first + 1
  if line[first] == '0' && line.get(next) is Some('x' | 'X') {
    let end = @lexer.take_while(line, next + 1, c => {
      digit(c) || c is ('a'..<='f' | 'A'..<='F')
    })
    if end > next + 1 {
      return end
    }
  }
  let mut end = @lexer.take_while(line, next, digit)
  if line.get(end) == Some('.') && line.get(end + 1) is Some(c) && digit(c) {
    end = @lexer.take_while(line, end + 1, digit)
  }
  if line.get(end) is Some('E' | 'e') {
    let from = if line.get(end + 1) is Some('~' | '+') {
      end + 2
    } else {
      end + 1
    }
    let exp = @lexer.take_while(line, from, digit)
    if exp > from {
      end = exp
    }
  }
  end
}

///|
fn keyword_candidate(line : String, start : Int32) -> String {
  // "suchthat" and "elsecase" are the longest Oz keywords.
  let mut end = start
  while end < line.length() && @lexer.ascii_word(line[end]) {
    if end - start == 8 {
      return ""
    }
    end += 1
  }
  if end == start {
    ""
  } else {
    line.unsafe_view(start~, end~).to_owned()
  }
}

///|
fn State::signature(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let phase = self.phase
  self.phase = Base
  if phase is FunctionBrace {
    if line.get(pos) == Some('{') {
      self.phase = FunctionName
      return (pos + 1, Some("bracket"))
    }
    return (pos, None)
  }
  let at = offset(line, pos)
  let ch = line.get(at)
  let end = if ch is Some('A'..<='Z') ||
    (phase is MethodName && ch is Some('a'..<='z')) {
    @lexer.take_while(line, at + 1, @lexer.ascii_word)
  } else if ch == Some('$') && phase is FunctionName {
    at + 1
  } else if ch == Some('\u0060') {
    let mut last = at
    for i in (at + 1)..<line.length() {
      if line[i] is ('\n' | '\r' | '\u2028' | '\u2029') {
        break
      }
      if i > at + 1 && line[i] == '\u0060' {
        last = i + 1
      }
    }
    last
  } else {
    at
  }
  (
    pos + (end - at),
    Some(if phase is ClassName { "variable-3" } else { "def" }),
  )
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  if pos < 0 {
    return (pos + 1, Some("comment"))
  }
  for i in pos..<(line.length() - 1) {
    if line[i] == '*' && line[i + 1] == '/' {
      self.phase = Base
      return (i + 2, Some("comment"))
    }
  }
  (line.length().max(pos), Some("comment"))
}

///|
fn State::string(
  self : State,
  line : String,
  pos : Int32,
  q : UInt16,
) -> (Int32, String?) {
  let (end, open) = @lexer.quoted_end(line, pos.max(0), q)
  self.phase = if open { Quoted(q) } else { Base }
  (end.max(pos), Some("string"))
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  match self.phase {
    Comment => return self.comment(line, pos)
    Quoted(q) => return self.string(line, pos, q)
    _ => ()
  }
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if !(self.phase is Base) {
    return self.signature(line, pos)
  }
  let at = offset(line, pos)
  let first = line.get(at)
  if first is Some('{' | '}') {
    return (pos + 1, Some("bracket"))
  }
  if first == Some('[') && line.get(at + 1) == Some(']') {
    return (pos + 2, Some("keyword"))
  }
  let ops = match first {
    Some(':' | '<' | '>' | '=' | '\\' | '!' | '.') => true
    _ => false
  }
  if ops {
    for op in compound {
      if op.length() <= line.length() - at &&
        line.unsafe_view(start=at, end=at + op.length()) == op[:] {
        return (pos + op.length(), Some("operator"))
      }
    }
  }
  if first is Some('a'..<='z') {
    let name = keyword_candidate(line, at)
    if atoms.contains(name) {
      return (pos + name.length(), Some("atom"))
    }
    if opening.contains(name) {
      self.depth += 1
      self.phase = match name {
        "proc" | "fun" => FunctionBrace
        "class" => ClassName
        "meth" => MethodName
        _ => Base
      }
      return (pos + name.length(), Some("keyword"))
    }
    if name == "end" {
      self.depth -= 1
      return (pos + 3, Some("keyword"))
    }
    if middle_set.contains(name) || common.contains(name) {
      return (pos + name.length(), Some("keyword"))
    }
  }
  let next = if pos < line.length() { pos + 1 } else { pos }
  match ch {
    Some('"' | '\'' as q) => self.string(line, next, q)
    Some('0'..<='9') => (number_end(line, pos), Some("number"))
    Some('~') =>
      if line.get(next) is Some(c) && digit(c) {
        (number_end(line, pos), Some("number"))
      } else {
        (next, None)
      }
    Some('%') => (line.length(), Some("comment"))
    Some('/') if line.get(next) == Some('*') => {
      self.phase = Comment
      self.comment(line, next + 1)
    }
    Some(
      '^'
      | '@'
      | '!'
      | '|'
      | '<'
      | '>'
      | '#'
      | '.'
      | '*'
      | '-'
      | '+'
      | '\\'
      | '/'
      | ','
      | '=',
    ) => (next, Some("operator"))
    _ =>
      (
        if next >= 0 && next < line.length() {
          @lexer.take_while(line, next, @lexer.ascii_word)
        } else {
          next
        },
        Some("variable"),
      )
  }
}

///|
/// Indentation for a prospective line, accounting for middle and closing keywords.
pub fn State::indentation(self : State, after : String) -> Int32 {
  let first = keyword_candidate(after, @tokenizer.whitespace_end(after, 0))
  if first == "end" || middle_set.contains(first) || after.contains("[]") {
    self.indent_unit * (self.depth - 1)
  } else {
    self.indent_unit * self.depth.max(0)
  }
}

///|
/// Highlight one line, retaining signature, comment and indentation state.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    let (end, style) = self.read_token(line, pos)
    if end == pos {
      self.read_token(line, pos)
    } else {
      (end, style)
    }
  })
}

///|
/// Highlight an entire Oz document with line-relative UTF-16 spans.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
pub fn closing_keywords() -> Array[String] {
  let words = middle.copy()
  words.push("end")
  words
}
