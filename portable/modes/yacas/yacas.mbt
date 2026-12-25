///|
let bodied_ops : Set[String] = Set([
  "Assert", "BackQuote", "D", "Defun", "Deriv", "For", "ForEach", "FromFile", "FromString",
  "Function", "Integrate", "InverseTaylor", "Limit", "LocalSymbols", "Macro", "MacroRule",
  "MacroRulePattern", "NIntegrate", "Rule", "RulePattern", "Subst", "TD", "TExplicitSum",
  "TSum", "Taylor", "Taylor1", "Taylor2", "Taylor3", "ToFile", "ToStdout", "ToString",
  "TraceRule", "Until", "While",
])

///|
priv enum Phase {
  Base
  Quoted
  Comment
}

///|
priv enum Scope {
  Body
  Closing(UInt16)
}

///|
struct State {
  mut phase : Phase
  scopes : Array[Scope]
}

///|
/// Start a Yacas document with no open literal, comment, or scope.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Base, scopes: [], }
}

///|
fn name_start(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '$' | '\'')
}

///|
fn name_end(line : String, pos : Int32) -> Int32 {
  @lexer.take_while(line, pos, c => name_start(c) || c is ('0'..<='9'))
}

///|
fn digits_end(line : String, pos : Int32) -> Int32 {
  @lexer.take_while(line, pos, c => c is ('0'..<='9'))
}

///|
fn exponent_end(line : String, pos : Int32) -> Int32 {
  guard line.get(pos) is Some('e' | 'E') else { return pos }
  let digits = if line.get(pos + 1) is Some('+' | '-') {
    pos + 2
  } else {
    pos + 1
  }
  let end = digits_end(line, digits.min(line.length()))
  if end > digits {
    end
  } else {
    pos
  }
}

///|
fn State::quoted(self : State, line : String, pos : Int32) -> (Int32, String?) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    if line[i] == '"' && !escaped {
      self.phase = Base
      return (i + 1, Some("string"))
    }
    escaped = line[i] == '\\' && !escaped
  }
  self.phase = Quoted
  (pos.max(line.length()), Some("string"))
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  for i in pos.max(0)..<(line.length() - 1) {
    if line[i] == '*' && line[i + 1] == '/' {
      self.phase = Base
      return (i + 2, Some("comment"))
    }
  }
  self.phase = Comment
  (pos.max(line.length()), Some("comment"))
}

///|
fn State::bracket(self : State, c : UInt16) -> Unit {
  match c {
    '[' => {
      if self.scopes.last() is Some(Body) {
        ignore(self.scopes.pop())
      }
      self.scopes.push(Closing(']'))
    }
    '{' => self.scopes.push(Closing('}'))
    '(' => self.scopes.push(Closing(')'))
    ';' =>
      while self.scopes.last() is Some(Body) {
        ignore(self.scopes.pop())
      }
    _ =>
      if self.scopes.last() is Some(Closing(close)) && c == close {
        ignore(self.scopes.pop())
      }
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let unit = line.get(pos)
  if unit is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.phase {
    Quoted => return self.quoted(line, pos)
    Comment => return self.comment(line, pos)
    Base => ()
  }
  match unit {
    Some('"') => return self.quoted(line, pos + 1)
    Some('/') if line.get(pos + 1) == Some('*') =>
      return self.comment(line, pos + 2)
    Some('/') if line.get(pos + 1) == Some('/') =>
      return (line.length(), Some("comment"))
    Some('[' | ']' | '{' | '}' | '(' | ')' | ';' as c) => self.bracket(c)
    _ => ()
  }
  // Upstream backs up after peeking, then matches words on a JS slice.
  let cursor = if pos >= line.length() { pos - 1 } else { pos }
  let from = if cursor < 0 { (line.length() + cursor).max(0) } else { cursor }
  let delta = cursor - from
  let invalid_end = () => {
    // Keep the upstream backed-up cursor for an explicit EOL probe.
    // A live cursor (including a virtual negative offset) must make progress.
    if pos >= line.length() {
      cursor
    } else if unit is Some(u) {
      pos + width(u)
    } else {
      pos + 1
    }
  }
  guard line.get(from) is Some(c) else { return (invalid_end(), Some("error")) }
  match c {
    '0'..<='9' => {
      let digit = digits_end(line, from + 1)
      let rule = @lexer.take_while(line, digit, u => u == ' ')
      if line.get(rule) == Some('#') {
        return (delta + rule + 1, Some("qualifier"))
      }
      let fraction = if line.get(digit) == Some('.') {
        digits_end(line, digit + 1)
      } else {
        digit
      }
      (delta + exponent_end(line, fraction), Some("number"))
    }
    '.' if line.get(from + 1) is Some('0'..<='9') =>
      (delta + exponent_end(line, digits_end(line, from + 1)), Some("number"))
    _ if name_start(c) || c == '_' => {
      let end = if c == '_' { from } else { name_end(line, from + 1) }
      if line.get(end) == Some('_') &&
        line.get(end + 1) is Some(t) &&
        name_start(t) {
        return (delta + name_end(line, end + 2), Some("variable-3"))
      }
      if c == '_' {
        return (cursor + 1, Some("operator"))
      }
      let after = @tokenizer.whitespace_end(line, end)
      if line.get(after) == Some('(') {
        if bodied_ops.contains(line[from:end].to_owned()) {
          self.scopes.push(Body)
        }
        return (delta + after, Some("variable"))
      }
      (delta + end, Some("variable-2"))
    }
    '[' | ']' | '{' | '}' | '(' | ')' => (cursor + 1, Some("bracket"))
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
    | '^'
    | '?'
    | '!'
    | '%'
    | '#' => (cursor + 1, Some("operator"))
    _ => (invalid_end(), Some("error"))
  }
}

///|
/// Tokenize an incremental line with scalar-aligned UTF-16 spans.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Tokenize a full Yacas document.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
