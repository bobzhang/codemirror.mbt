///|
priv struct Config {
  keywords : Set[String]
  builtins : Set[String]
  types : Set[String]
  multi_line_strings : Bool
}

///|
priv enum Phase {
  Base
  Comment
  Quoted(UInt16)
}

///|
struct State {
  conf : Config
  mut phase : Phase
}

///|
/// Start a Pig Latin document using the built-in Pig word lists. Custom lists
/// replace the corresponding defaults; use uppercase spellings as dictionary
/// keys. Word comparisons use Unicode 18 full uppercase mapping.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  keywords? : Array[String],
  builtins? : Array[String],
  types? : Array[String],
  multi_line_strings~ : Bool = false,
) -> State {
  let conf : Config = {
    keywords: match keywords {
      Some(xs) => Set::from_array(xs)
      None => default_keywords
    },
    builtins: match builtins {
      Some(xs) => Set::from_array(xs)
      None => default_builtins
    },
    types: match types {
      Some(xs) => Set::from_array(xs)
      None => default_types
    },
    multi_line_strings,
  }
  { conf, phase: Base, }
}

///|
fn operator(c : UInt16) -> Bool {
  c
  is ('*'
  | '+'
  | '-'
  | '%'
  | '<'
  | '>'
  | '='
  | '&'
  | '?'
  | ':'
  | '/'
  | '!'
  | '|')
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  if pos < 0 {
    return (pos + 1, Some("comment"))
  }
  for i in pos..<line.length() {
    if line[i] == '*' && line.get(i + 1) == Some('/') {
      self.phase = Base
      return (i + 2, Some("comment"))
    }
  }
  (line.length().max(pos), Some("comment"))
}

///|
fn State::quoted(
  self : State,
  line : String,
  pos : Int32,
  quote : UInt16,
) -> (Int32, String?) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == quote && !escaped {
      self.phase = Base
      return (i + 1, Some("error"))
    }
    escaped = !escaped && c == '\\'
  }
  self.phase = if escaped || self.conf.multi_line_strings {
    Quoted(quote)
  } else {
    Base
  }
  (line.length().max(pos), Some("error"))
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn lookup_key(line : String, start : Int32, end : Int32) -> String {
  let from = slice_index(line, start)
  let until = slice_index(line, end).max(from)
  // current() preserves raw UTF-16 boundaries during editor delegation.
  @case_mapping.uppercase(line.unsafe_view(start=from, end=until))
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.phase {
    Quoted(q) => return self.quoted(line, pos, q)
    Comment => return self.comment(line, pos)
    Base => ()
  }
  let next = match ch {
    Some(c) => pos + width(c)
    None if pos < line.length() => pos + 1
    None => pos
  }
  match ch {
    Some('\'' | '"' as quote) => return self.quoted(line, next, quote)
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | '.') =>
      return (next, None)
    Some('0'..<='9') =>
      return (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
      )
    Some('/') if line.get(next) == Some('*') => {
      self.phase = Comment
      return self.comment(line, next + 1)
    }
    Some('-') if line.get(next) == Some('-') =>
      return (line.length(), Some("comment"))
    Some(c) if operator(c) =>
      return (@lexer.take_while(line, next, operator), Some("operator"))
    _ => ()
  }
  let mut end = if next >= 0 && next < line.length() {
    @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '$')
  } else {
    next
  }
  if self.conf.keywords.is_empty() &&
    self.conf.builtins.is_empty() &&
    self.conf.types.is_empty() {
    return (end, Some("variable"))
  }
  let mut upper = lookup_key(line, start, end)
  if self.conf.keywords.contains(upper) {
    match line.get(end) {
      Some(')' | '.') => {
        end += 1
        upper = lookup_key(line, start, end)
      }
      _ => return (end, Some("keyword"))
    }
  }
  let style = if self.conf.builtins.contains(upper) {
    "variable-2"
  } else if self.conf.types.contains(upper) {
    "variable-3"
  } else {
    "variable"
  }
  (end, Some(style))
}

///|
/// Highlight one Pig Latin line, retaining multiline comments and strings.
///
/// ```mbt check
/// test {
///   assert_eq(@pig.State::new().tokenize_line("LOAD")[0].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Highlight a Pig Latin document using the default MIME configuration.
///
/// ```mbt check
/// test {
///   assert_eq(@pig.tokenize("LOAD\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  self.read_token(line, pos, start, _ => 1)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
