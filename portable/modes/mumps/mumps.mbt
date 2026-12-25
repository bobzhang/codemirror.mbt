///|
let commands : Set[String] = Set::from_array([
  "break", "close", "do", "else", "for", "goto", "halt", "hang", "if", "job", "kill",
  "lock", "merge", "new", "open", "quit", "read", "set", "tcommit", "trollback",
  "tstart", "use", "view", "write", "xecute", "b", "c", "d", "e", "f", "g", "h",
  "i", "j", "k", "l", "m", "n", "o", "q", "r", "s", "tc", "tro", "ts", "u", "v",
  "w", "x",
])

///|
let intrinsics : Set[String] = Set::from_array([
  "ascii", "char", "data", "ecode", "estack", "etrap", "extract", "find", "fnumber",
  "get", "horolog", "io", "increment", "job", "justify", "length", "name", "next",
  "order", "piece", "qlength", "qsubscript", "query", "quit", "random", "reverse",
  "select", "stack", "test", "text", "translate", "view", "x", "y", "a", "c", "d",
  "e", "ec", "es", "et", "f", "fn", "g", "h", "i", "j", "l", "n", "na", "o", "p",
  "q", "ql", "qs", "r", "re", "s", "st", "t", "tr", "v", "z",
])

///|
let longest_keyword : Int32 = commands
  .iter()
  .concat(intrinsics.iter())
  .fold(init=0, (n, word) => n.max(word.length()))

///|
priv enum Context {
  Argument
  BeforeCommand
  Command
  Postcondition
}

///|
struct State {
  mut label : Bool
  mut context : Context
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { label: false, context: Argument, }
}

///|
fn alphanumeric(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9')
}

///|
fn classify(
  line : String,
  pos : Int32,
  command : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let raw = line.get(pos)
  if raw == Some(';') {
    return (line.length(), Some("comment"))
  }
  // skipTo('"') in this mode matches the current quote.
  if raw == Some('"') {
    return (pos + 1, Some("string"))
  }
  // Regex rules see JS slice(pos), including when an embedded cursor is negative.
  let start = if pos < 0 { (line.length() + pos).max(0) } else { pos }
  guard line.get(start) is Some(c) else { return (pos, Some("operator")) }
  if c is ('0'..<='9' | '+' | '-') {
    lexmatch line[start:] {
      (re"^[+\-]?[0-9]+([.][0-9]+)?([eE][+\-]?[0-9]+)?" as n, after=_) =>
        return (pos + n.length(), Some("number"))
      _ => ()
    }
  }
  match (c, line.get(start + 1)) {
    ('\'', Some('=' | '<' | '>'))
    | ('<' | '>', Some('='))
    | ('[' | '(' | ')' | '|', Some(']')) => return (pos + 2, Some("operator"))
    _ => ()
  }
  match c {
    '+'
    | '-'
    | '*'
    | '/'
    | '&'
    | '#'
    | '!'
    | '_'
    | '?'
    | '\\'
    | '<'
    | '>'
    | '='
    | '\''
    | '['
    | ']' => return (pos + 1, Some("operator"))
    '.' | ',' | ':' => return (pos + 1, None)
    _ => ()
  }
  if raw is Some('(' | ')') {
    return (pos + 1, Some("bracket"))
  }
  if c == '$' {
    let body = start + 1
    let mut end = body
    while end < line.length() &&
          end - body < longest_keyword &&
          alphanumeric(line[end]) {
      end += 1
    }
    let boundary = !(line.get(end) is Some(u) && @lexer.ascii_word(u))
    if end > body &&
      boundary &&
      intrinsics.contains(line[body:end].to_lower().to_owned()) {
      return (pos + (end - start), Some("builtin"))
    }
  } else if c is ('A'..<='Z' | 'a'..<='z' | '%') {
    let end = @lexer.take_while(line, start + 1, alphanumeric)
    // An underscore defeats the regex word boundary but starts its own token.
    if command &&
      end - start <= longest_keyword &&
      line.get(end) != Some('_') &&
      commands.contains(line[start:end].to_lower().to_owned()) {
      return (pos + (end - start), Some("variable-2"))
    }
    return (pos + (end - start), Some("variable"))
  }
  match raw {
    Some('$' | '^') => (pos + 1, Some("builtin"))
    Some('@') => (pos + 1, Some("string-2"))
    Some(c) => (pos + width(c), Some("error"))
    None => (pos + 1, Some("error"))
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if sol {
    self.label = true
    self.context = Argument
  }
  match line.get(pos) {
    Some(' ' | '\t') => {
      self.label = false
      self.context = match self.context {
        Argument | BeforeCommand => BeforeCommand
        Command | Postcondition => Argument
      }
    }
    ch => {
      if ch == Some('(') {
        self.label = false
      }
      if ch != Some('.') && self.context is (BeforeCommand | Command) {
        self.context = if ch == Some(':') { Postcondition } else { Command }
      }
    }
  }
  let (end, style) = classify(
    line,
    pos,
    self.context is (BeforeCommand | Command),
    width,
  )
  (end, if self.label { Some("tag") } else { style })
}

///|
/// Tokenize one MUMPS source line. Spaces separate command and argument contexts.
///
/// ```mbt check
/// test {
///   assert_eq(@mumps.tokenize_line(" SET X=1")[1].style, Some("variable-2"))
/// }
/// ```
pub fn tokenize_line(line : String) -> Array[@tokenizer.Span] {
  let state = State::new()
  @tokenizer.spans(line, pos => {
    state.read_token(line, pos, pos == 0, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Tokenize a MUMPS document into line-relative UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@mumps.tokenize("label\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  @tokenizer.lines(text).map(tokenize_line).collect()
}

///|
/// Read one token at a UTF-16 offset, accounting for a virtual line start.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  self.read_token(line, pos, sol, _ => 1)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
