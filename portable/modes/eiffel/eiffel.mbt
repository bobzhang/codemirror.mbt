///|
let keywords : Set[String] = Set([
  "note", "across", "when", "variant", "until", "unique", "undefine", "then", "strip",
  "select", "retry", "rescue", "require", "rename", "reference", "redefine", "prefix",
  "once", "old", "obsolete", "loop", "local", "like", "is", "inspect", "infix", "include",
  "if", "frozen", "from", "external", "export", "ensure", "end", "elseif", "else",
  "do", "creation", "create", "check", "alias", "agent", "separate", "invariant",
  "inherit", "indexing", "feature", "expanded", "deferred", "class", "Void", "True",
  "Result", "Precursor", "False", "Current", "create", "attached", "detachable",
  "as", "and", "implies", "not", "or",
])

///|
let longest_keyword : Int32 = keywords
  .iter()
  .fold(init=0, (n, word) => n.max(word.length()))

///|
struct State {
  mut quote : UInt16?
}

///|
/// Start highlighting an Eiffel document outside a literal.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { quote: None, }
}

///|
fn operator(c : UInt16) -> Bool {
  c is ('=' | '+' | '-' | '/' | '*' | '^' | '%' | '<' | '>' | '~')
}

///|
/// The decimal regexp also accepts an unanchored dot and digits at the end.
/// Embedded callers can leave a low surrogate at the beginning of the view.
fn decimal_suffix(word : StringView) -> Bool {
  let mut i = word.length()
  while i > 0 && word[i - 1] is ('0'..<='9') {
    i -= 1
  }
  i < word.length() && i > 0 && word[i - 1] == '.'
}

///|
fn classify(word : StringView) -> String {
  if word.length() <= longest_keyword && keywords.contains(word.to_owned()) {
    return "keyword"
  }
  if word is (":=" | "and then" | "<<" | ">>") {
    return "operator"
  }
  lexmatch word {
    re"^[A-Z][A-Z_0-9]*$" => "tag"
    re"^(0[bB][01]+|0[cC][0-7]+|0[xX][a-fA-F0-9]+|[0-9]+)$" => "number"
    (re"^[0-9]+[.]", after=_) => "number"
    _ => if decimal_suffix(word) { "number" } else { "variable" }
  }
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
      self.quote = None
      return (i + 1, Some("string"))
    }
    escaped = c == '%' && !escaped
  }
  self.quote = Some(quote)
  (line.length().max(pos), Some("string"))
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if self.quote is Some(quote) {
    return self.quoted(line, pos, quote)
  }
  guard line.get(pos) is Some(c) else {
    return (if pos < 0 { pos + 1 } else { pos }, None)
  }
  if @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if c is ('"' | '\'') {
    return self.quoted(line, pos + 1, c)
  }
  if c == '-' && line.get(pos + 1) == Some('-') {
    return (line.length(), Some("comment"))
  }
  if c == ':' && line.get(pos + 1) == Some('=') {
    return (pos + 2, Some("operator"))
  }
  if operator(c) {
    return (@lexer.take_while(line, pos + 1, operator), Some("operator"))
  }
  guard @lexer.ascii_word(c) else { return (pos + width(c), None) }
  let body_end = if c is ('0'..<='9') {
    @lexer.take_while(line, pos + 1, u => {
      u is ('x' | 'X' | 'b' | 'B' | 'c' | 'C' | '0'..<='9' | '.')
    })
  } else {
    @lexer.take_while(line, pos + 1, @lexer.ascii_word)
  }
  let end = if line.get(body_end) is Some('?' | '!') {
    body_end + 1
  } else {
    body_end
  }
  // A nested stream's current() may begin before pos or inside a surrogate pair.
  let from = if start < 0 { (line.length() + start).max(0) } else { start }
  let word = line.unsafe_view(start=from.min(end), end~)
  (end, Some(classify(word)))
}

///|
/// Highlight one source line, carrying an open string or character literal forward.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Return line-relative UTF-16 spans for an Eiffel document.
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
/// Read one raw UTF-16 token at the host cursor.
pub fn State::read_code_unit_token(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
) -> (Int32, String?) {
  self.read_token(line, pos, start, _ => 1)
}
