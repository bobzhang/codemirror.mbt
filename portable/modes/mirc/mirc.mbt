// mIRC scripting from the CodeMirror 5 mode.

///|
fn word_set(value : String) -> Set[String] {
  Set::from_array(value.split(" ").map(v => v.to_owned()).collect())
}

///|
let specials : Set[String] = word_set(specials_str)

///|
let keywords : Set[String] = word_set(keywords_str)

///|
let functions : Set[String] = word_set(functions_str)

///|
priv enum Phase {
  Base
  Comment
  Unparsed
}

///|
struct State {
  mut phase : Phase
  mut before_params : Bool
  mut in_params : Bool
}

///|
/// Start an independent mIRC script.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Base, before_params: false, in_params: false, }
}

///|
fn is_operator(c : UInt16) -> Bool {
  c
  is ('+'
  | '-'
  | '*'
  | '&'
  | '%'
  | '='
  | '<'
  | '>'
  | '!'
  | '?'
  | '^'
  | '/'
  | '|')
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  for i in pos.max(0)..<line.length() {
    if line[i] == '*' && line.get(i + 1) == Some('/') {
      self.phase = Base
      return (i + 2, Some("comment"))
    }
  }
  (line.length().max(pos), Some("comment"))
}

///|
fn State::unparsed(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  // Both closing parentheses and the semicolon must appear in the same token.
  let mut closing = 0
  for i in pos.max(0)..<line.length() {
    match line[i] {
      ';' if closing == 2 => {
        self.phase = Base
        return (i + 1, Some("meta"))
      }
      ')' => closing += 1
      ' ' => ()
      _ => closing = 0
    }
  }
  (line.length().max(pos), Some("meta"))
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  lower_word : (Int32, Int32) -> String,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.phase {
    Comment => return self.comment(line, pos)
    Unparsed => return self.unparsed(line, pos)
    Base => ()
  }
  let before = self.before_params
  self.before_params = false
  let next = if pos < line.length() { pos + 1 } else { pos }
  match ch {
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | '.') => {
      if ch == Some('(') && before {
        self.in_params = true
      }
      if ch == Some(')') {
        self.in_params = false
      }
      (next, None)
    }
    Some('0'..<='9') =>
      (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
      )
    Some('\\') => {
      let escaped = if line.get(next) == Some('\\') { next + 1 } else { next }
      let end = match line.get(escaped) {
        None | Some('\r' | '\n' | '\u{2028}' | '\u{2029}') => escaped
        _ => escaped + 1
      }
      (end, Some("number"))
    }
    Some('/') if line.get(next) == Some('*') => {
      self.phase = Comment
      self.comment(line, next + 1)
    }
    Some(';') => {
      let open = @lexer.take_while(line, next, c => c == ' ')
      if line.get(open) == Some('(') {
        let inner = @lexer.take_while(line, open + 1, c => c == ' ')
        if line.get(inner) == Some('(') {
          self.phase = Unparsed
          return self.unparsed(line, inner + 1)
        }
      }
      if !self.in_params {
        return (line.length(), Some("comment"))
      }
      self.word(line, pos, next, lower_word)
    }
    Some('"') =>
      (
        if line.get(next) == Some('"') {
          next + 1
        } else {
          next
        },
        Some("keyword"),
      )
    Some('$') => {
      let end = @lexer.take_while(line, next, c => {
        @lexer.ascii_word(c) || c is ('$' | '.' | ':')
      })
      if specials.contains(lower_word(pos, end)) {
        (end, Some("keyword"))
      } else {
        self.before_params = true
        (end, Some("builtin"))
      }
    }
    Some('%') => {
      let end = @lexer.take_while(line, next, c => {
        !@tokenizer.is_space(c) && !(c is (',' | '(' | ')'))
      })
      self.before_params = true
      (end, Some("string"))
    }
    Some(c) if is_operator(c) =>
      (@lexer.take_while(line, next, is_operator), Some("operator"))
    _ => self.word(line, pos, next, lower_word)
  }
}

///|
fn State::word(
  self : State,
  line : String,
  pos : Int32,
  next : Int32,
  lower_word : (Int32, Int32) -> String,
) -> (Int32, String?) {
  let end = if next >= 0 && next < line.length() {
    @lexer.take_while(line, next, c => {
      @lexer.ascii_word(c) || c is ('$' | '{' | '}')
    })
  } else {
    next
  }
  let name = lower_word(pos, end)
  if keywords.contains(name) {
    return (end, Some("keyword"))
  }
  if functions.contains(name) {
    self.before_params = true
    return (end, Some("keyword"))
  }
  (end, None)
}

///|
/// Highlight a line, carrying parameter, block-comment and unparsed-block state.
/// Each span ends on a Unicode scalar boundary and counts UTF-16 units.
///
/// ```mbt check
/// test {
///   assert_eq(@mirc.State::new().tokenize_line("ECHO")[0].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    self.read_token(line, pos, (start, end) => {
      // The dictionary is ASCII. A word containing half a scalar cannot match.
      if line[start].is_trailing_surrogate() ||
        (end < line.length() && line[end].is_trailing_surrogate()) {
        return ""
      }
      match line[start:end] {
        ['K', .. rest] => "k" + rest.to_owned().to_lower()
        word => word.to_owned().to_lower()
      }
    })
  })
}

///|
/// Return line-relative token spans for an entire script.
///
/// ```mbt check
/// test {
///   assert_eq(@mirc.tokenize("; remark\n42")[1][0].style, Some("number"))
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}
