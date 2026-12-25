// Haskell syntax and continuation state from CodeMirror 5.

///|
priv enum Context {
  Normal
  Comment(String, Int32)
  StringGap
}

///|
struct State {
  words : Map[String, String]
  max_word : Int32
  mut context : Context
}

///|
let max_builtin : Int32 = well_known_words
  .keys()
  .fold(init=0, (n, w) => n.max(w.length()))

///|
/// Start a Haskell document. An override assigns a style to an exact token,
/// including punctuation or a token otherwise classified as a comment.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(override_keywords? : Map[String, String]) -> State {
  match override_keywords {
    Some(extra) => {
      let words = well_known_words.copy()
      let mut max_word = max_builtin
      for k, v in extra {
        words[k] = v
        max_word = max_word.max(k.length())
      }
      { words, max_word, context: Normal, }
    }
    None => { words: well_known_words, max_word: max_builtin, context: Normal, }
  }
}

///|
fn white(c : UInt16) -> Bool {
  c is (' ' | '\t' | '\u{b}' | '\u{c}')
}

///|
fn symbol(c : UInt16) -> Bool {
  "-!#$%&*+./<=>?@\\^|~:".contains_code_unit(c)
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn State::comment(
  self : State,
  line : String,
  start : Int32,
  style : String,
  depth : Int32,
) -> (Int32, String?) {
  let mut nest = depth
  let mut i = start.max(0)
  while i < line.length() {
    if line[i] == '{' && line.get(i + 1) == Some('-') {
      nest += 1
      i += 2
    } else if line[i] == '-' && line.get(i + 1) == Some('}') {
      nest -= 1
      i += 2
      if nest == 0 {
        self.context = Normal
        return (i, Some(style))
      }
    } else {
      i += 1
    }
  }
  self.context = Comment(style, nest)
  (i, Some(style))
}

///|
fn State::string_body(
  self : State,
  line : String,
  start : Int32,
) -> (Int32, String?) {
  let mut i = start.max(0)
  while i < line.length() {
    let c = line[i]
    i += 1
    if c == '"' {
      self.context = Normal
      return (i, Some("string"))
    }
    if c == '\\' {
      if i == line.length() || (line.get(i) is Some(w) && white(w)) {
        self.context = StringGap
        return ((i + 1).min(line.length()), Some("string"))
      }
      i += 1
    }
  }
  self.context = Normal
  (i, Some("string error"))
}

///|
fn number(line : String, pos : Int32) -> (Int32, String?) {
  if line[pos] == '0' {
    match line.get(pos + 1) {
      Some('x' | 'X') =>
        return (
          @lexer.take_while(line, pos + 2, c => {
            digit(c) || c is ('a'..<='f' | 'A'..<='F')
          }),
          Some("integer"),
        )
      Some('o' | 'O') =>
        return (
          @lexer.take_while(line, pos + 2, c => c is ('0'..<='7')),
          Some("number"),
        )
      _ => ()
    }
  }
  let mut i = @lexer.take_while(line, pos + 1, digit)
  if line.get(i) == Some('.') && line.get(i + 1) is Some(d) && digit(d) {
    i = @lexer.take_while(line, i + 2, digit)
  }
  if line.get(i) is Some('e' | 'E') {
    i += 1
    if line.get(i) is Some('-' | '+') {
      i += 1
    }
    i = @lexer.take_while(line, i, digit)
  }
  (i, Some("number"))
}

///|
fn step(line : String, pos : Int32, width : (UInt16) -> Int32) -> Int32 {
  if line.get(pos) is Some(c) {
    pos + width(c)
  } else if pos < 0 {
    pos + 1
  } else {
    pos
  }
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  match self.context {
    Comment(style, depth) => return self.comment(line, pos, style, depth)
    StringGap => {
      if line.get(pos) == Some('\\') {
        return self.string_body(line, pos + 1)
      }
      self.context = Normal
      return (step(line, pos, width), Some("error"))
    }
    Normal => ()
  }
  guard line.get(pos) is Some(c) else {
    // Negative charAt returns an empty string; at EOL the upstream /[a-z_]/
    // test coerces undefined to a matching word.
    return if pos < 0 {
      (pos + 1, Some("error"))
    } else {
      (pos, Some("variable"))
    }
  }
  if white(c) {
    return (@lexer.take_while(line, pos + 1, white), None)
  }
  if c == '{' && line.get(pos + 1) == Some('-') {
    if line.get(pos + 2) == Some('#') {
      return self.comment(line, pos + 3, "meta", 1)
    }
    return self.comment(line, pos + 2, "comment", 1)
  }
  if "(),;[]`{}".contains_code_unit(c) {
    return (pos + 1, None)
  }
  if c == '\'' {
    let start = if line.get(pos + 1) == Some('\\') { pos + 2 } else { pos + 1 }
    let end = step(line, start, width)
    return if line.get(end) == Some('\'') {
      (end + 1, Some("string"))
    } else {
      (end, Some("string error"))
    }
  }
  if c == '"' {
    return self.string_body(line, pos + 1)
  }
  if c is ('a'..<='z' | 'A'..<='Z' | '_') {
    let end = @lexer.take_while(line, pos + 1, u => {
      @lexer.ascii_word(u) || u == '\'' || u >= 0xa1
    })
    if c is ('A'..<='Z') {
      if line.get(end) == Some('.') {
        return (end + 1, Some("qualifier"))
      }
      return (end, Some("variable-2"))
    }
    return (end, Some("variable"))
  }
  if digit(c) {
    return number(line, pos)
  }
  if c == '.' && line.get(pos + 1) == Some('.') {
    return (pos + 2, Some("keyword"))
  }
  if symbol(c) {
    let mut i = pos + 1
    if c == '-' && line.get(i) == Some('-') {
      i = @lexer.take_while(line, i + 1, u => u == '-')
      guard line.get(i) is Some(u) && symbol(u) else {
        return (line.length(), Some("comment"))
      }
    }
    return (
      @lexer.take_while(line, i, symbol),
      Some(if c == ':' { "variable-2" } else { "variable" }),
    )
  }
  (pos + width(c), Some("error"))
}

///|
fn State::style(self : State, text : String, fallback : String?) -> String? {
  match self.words.get(text) {
    Some(s) => Some(s)
    None => fallback
  }
}

///|
/// Highlight one physical line, keeping nested comments, pragmas and string
/// gaps for the next line. Standalone character literals consume one scalar.
///
/// ```mbt check
/// test {
///   let s = @haskell.State::new()
///   assert_eq(s.tokenize_line("{- {- nested -}")[0].style, Some("comment"))
///   assert_eq(s.tokenize_line("-} data")[2].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    let (end, style) = self.read(line, pos, @tokenizer.scalar_width)
    let resolved = if end - pos <= self.max_word {
      self.style(line[pos:end].to_owned(), style)
    } else {
      style
    }
    (end, resolved)
  }).collect()
}

///|
/// Highlight a document into line-relative UTF-16 spans on scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(@haskell.tokenize("main = print '𠮷'")[0][6].end, 17)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one UTF-16 token and resolve keywords against the host's token start.
pub fn State::read_token(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?) {
  let (end, style) = self.read(line, pos, _ => 1)
  let token = @lexer.token_view(line[:], start, end)
  if token.length() <= self.max_word {
    (end, self.style(token.to_owned(), style))
  } else {
    (end, style)
  }
}
