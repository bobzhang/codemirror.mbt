///|
fn words(s : String) -> Set[String] {
  Set::from_array(s.split(" ").map(v => v.to_owned()).collect())
}

///|
let block_keywords : Set[String] = words(
  "catch class do else finally for if switch try while",
)

///|
let data_types : Set[String] = words(variable_3_str)

///|
let styles : Map[String, String] = {
  let map = Map([])
  for
    (keys, style) in [
      ("true false null", "atom"),
      (builtin_str, "builtin"),
      (variable_3_str, "variable-3"),
      (variable_2_str, "variable-2"),
      (variable_str, "variable"),
      (keyword_str, "keyword"),
    ] {
    for word in keys.split(" ") {
      map[word.to_owned()] = style
    }
  }
  map
}

///|
priv enum Phase {
  Base
  Quoted(UInt16)
  Comment
}

///|
struct State {
  mut phase : Phase
  mut line_start : Bool
}

///|
/// Start an ECL document in ordinary tokenization mode.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Base, line_start: true, }
}

///|
fn operator(c : UInt16) -> Bool {
  c is ('+' | '-' | '*' | '&' | '%' | '=' | '<' | '>' | '!' | '?' | '|' | '/')
}

///|
fn State::quoted(
  self : State,
  line : String,
  pos : Int32,
  quote : UInt16,
) -> (Int32, String?) {
  let (end, continued) = @lexer.quoted_end(line, pos.max(0), quote)
  self.phase = if continued { Quoted(quote) } else { Base }
  (end.max(pos), Some("string"))
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  if pos < 0 {
    // The raw StringStream character at a negative position is the empty string.
    return (pos + 1, Some("comment"))
  }
  let mut i = pos
  while i < line.length() - 1 {
    if line[i] == '*' && line[i + 1] == '/' {
      self.phase = Base
      return (i + 2, Some("comment"))
    }
    i += 1
  }
  (line.length().max(pos), Some("comment"))
}

///|
fn State::base(
  self : State,
  input : @lexer.Input,
  pos : Int32,
  punctuation : (String) -> Unit,
) -> (Int32, String?) {
  let line = input.line
  let c = line.get(pos)
  let next = match c {
    Some(c) => pos + (input.width)(c)
    None if pos < line.length() => pos + 1
    None => pos
  }
  match c {
    Some('#') if self.line_start => return (line.length(), Some("meta"))
    Some('"' | '\'' as quote) => return self.quoted(line, next, quote)
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | ':' | '.') => {
      punctuation(line[pos:next].to_owned())
      return (next, None)
    }
    Some('0'..<='9') =>
      return (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
      )
    Some('/') if line.get(next) == Some('*') => {
      self.phase = Comment
      return self.comment(line, next + 1)
    }
    Some('/') if line.get(next) == Some('/') =>
      return (line.length(), Some("comment"))
    Some(c) if operator(c) =>
      return (@lexer.take_while(line, next, operator), Some("operator"))
    _ => ()
  }
  let end = if next >= 0 && next < line.length() {
    @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '$')
  } else {
    next
  }
  let word = (input.lowercase_word)(pos, end)
  if styles.get(word) is Some(style) {
    if block_keywords.contains(word) {
      punctuation("newstatement")
    }
    return (end, Some(style))
  }
  // Upstream isNaN() also accepts ECMAScript whitespace in a delegated
  // stream.current(), whose start can precede the token's own cursor.
  let mut stem = word.length()
  while stem > 0 {
    let c = word[stem - 1]
    if !(c is ('0'..<='9' | '_')) && !@tokenizer.is_space(c) {
      break
    }
    stem -= 1
  }
  let style = if stem > 1 &&
    stem < word.length() &&
    data_types.contains(word[:stem].to_owned()) {
    Some("variable-3")
  } else {
    None
  }
  (end, style)
}

///|
/// Read a non-whitespace token and report punctuation used for indentation.
pub fn State::read_nonspace(
  self : State,
  input : @lexer.Input,
  pos : Int32,
  punctuation : (String) -> Unit,
) -> (Int32, String?) {
  let (end, style) = match self.phase {
    Base => self.base(input, pos, punctuation)
    Quoted(quote) => self.quoted(input.line, pos, quote)
    Comment => self.comment(input.line, pos)
  }
  if !(style is Some("comment" | "meta")) {
    self.line_start = false
  }
  (end, style)
}

///|
/// Highlight one ECL source line, carrying escaped strings and block comments.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @ecl.State::new().tokenize_line("INTEGER4")[0].style,
///     Some("variable-3"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  self.start_line()
  @lexer.tokenize_line(line, (input, pos) => {
    if @tokenizer.is_space(line[pos]) {
      (@tokenizer.whitespace_end(line, pos), None)
    } else {
      self.read_nonspace(input, pos, _ => ())
    }
  })
}

///|
/// Return separate UTF-16 span arrays for the input lines.
///
/// ```mbt check
/// test {
///   assert_eq(@ecl.tokenize("x\r\n").length(), 2)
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
/// Begin the next logical line before consuming its leading whitespace.
pub fn State::start_line(self : State) -> Unit {
  self.line_start = true
}

///|
/// Whether the next token starts outside a string or block comment.
pub fn State::in_code(self : State) -> Bool {
  self.phase is Base
}
