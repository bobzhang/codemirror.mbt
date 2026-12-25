// OCaml, F# and Standard ML share the CodeMirror 5 mllike scanner.

///|
pub(all) enum Dialect {
  ML
  OCaml
  FSharp
  SML
}

///|
priv struct Config {
  words : Map[String, String]
  slash_comments : Bool
}

///|
let base_words : Array[String] = [
  "as", "do", "else", "end", "exception", "fun", "functor", "if", "in", "include",
  "let", "of", "open", "rec", "struct", "then", "type", "val", "while", "with",
]

///|
fn Config::new(extra : Json?, slash_comments : Bool) -> Config {
  let words = Map([])
  for w in base_words {
    words[w] = "keyword"
  }
  if extra is Some(Object(entries)) {
    for k, v in entries {
      if v is String(style) {
        words[k] = style
      }
    }
  }
  { words, slash_comments, }
}

///|
pub fn standard_specs() -> Array[(String, Json)] {
  mime_specs.map(entry => {
    let (mime, source) = entry
    (mime, @json.parse(source) catch { _ => Json::null() })
  })
}

///|
let standard_configs : Map[String, Config] = {
  let configs = Map([])
  configs["mllike"] = Config::new(None, false)
  for (mime, spec) in standard_specs() {
    if spec is Object(opts) {
      configs[mime] = Config::new(
        opts.get("extraWords"),
        opts.get("slashComments") is Some(True),
      )
    }
  }
  configs
}

///|
priv enum Context {
  Base
  Quoted
  LongString
  Comment(Int32)
}

///|
struct State {
  config : Config
  mut context : Context
}

///|
/// Start an OCaml, F#, Standard ML or generic ML-like document. Additional
/// word styles override the dialect's vocabulary for this document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  dialect~ : Dialect = OCaml,
  extra_words? : Map[String, String],
) -> State {
  let key = match dialect {
    ML => "mllike"
    OCaml => "text/x-ocaml"
    FSharp => "text/x-fsharp"
    SML => "text/x-sml"
  }
  let config = standard_configs[key]
  let config = match extra_words {
    None => config
    Some(extra) => {
      let words = config.words.copy()
      for k, v in extra {
        words[k] = v
      }
      { ..config, words, }
    }
  }
  { config, context: Base, }
}

///|
fn number_end(line : String, start : Int32, zero : Bool) -> Int32 {
  let mut end = start
  if zero {
    // The original checks these prefixes in sequence. A binary or hexadecimal
    // prefix can be followed by another prefix or a decimal continuation.
    if line.get(end) is Some('b' | 'B') {
      end = @lexer.take_while(line, end + 1, c => c is ('0' | '1'))
    }
    if line.get(end) is Some('x' | 'X') {
      end = @lexer.take_while(line, end + 1, c => {
        c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
      })
    }
    if line.get(end) is Some('o' | 'O') {
      return @lexer.take_while(line, end + 1, c => c is ('0'..<='7'))
    }
  }
  end = @lexer.take_while(line, end, c => c is ('0'..<='9' | '_'))
  if line.get(end) == Some('.') {
    end = @lexer.take_while(line, end + 1, c => c is ('0'..<='9'))
  }
  if line.get(end) is Some('e' | 'E') {
    end = @lexer.take_while(line, end + 1, c => c is ('0'..<='9' | '-' | '+'))
  }
  end
}

///|
fn State::quoted(self : State, line : String, start : Int32) -> Int32 {
  let mut escaped = false
  for i in start.max(0)..<line.length() {
    let c = line[i]
    if c == '"' && !escaped {
      self.context = Base
      return i + 1
    }
    escaped = !escaped && c == '\\'
  }
  self.context = Quoted
  start.max(line.length())
}

///|
fn State::long_string(self : State, line : String, start : Int32) -> Int32 {
  let view = line.clamped_view(start=start.max(0))
  if view.find("|}") is Some(i) {
    self.context = Base
    return view.start_offset() + i + 2
  }
  self.context = LongString
  start.max(line.length())
}

///|
fn State::comment(
  self : State,
  line : String,
  start : Int32,
  nesting : Int32,
) -> Int32 {
  if start >= line.length() {
    self.context = Comment(nesting)
    return start
  }
  let mut depth = nesting
  let begin = start.max(0)
  for i in (begin + 1)..<line.length() {
    match (line[i - 1], line[i]) {
      ('(', '*') => depth += 1
      ('*', ')') => {
        depth -= 1
        if depth == 0 {
          self.context = Base
          return i + 1
        }
      }
      _ => ()
    }
  }
  self.context = Comment(depth)
  start.max(line.length())
}

///|
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  current : (Int32) -> String,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.context {
    Quoted => return (self.quoted(line, pos), Some("string"))
    LongString => return (self.long_string(line, pos), Some("string"))
    Comment(depth) => return (self.comment(line, pos, depth), Some("comment"))
    Base => ()
  }
  let next = pos + 1
  match ch {
    Some('"') => (self.quoted(line, next), Some("string"))
    Some('{') if line.get(next) == Some('|') =>
      (self.long_string(line, next + 1), Some("string"))
    Some('(') if line.get(next) == Some('*') && line.get(next + 1) != Some(')') =>
      (self.comment(line, next + 1, 1), Some("comment"))
    Some('~' | '?') =>
      (@lexer.take_while(line, next, @lexer.ascii_word), Some("variable-2"))
    Some('`') =>
      (@lexer.take_while(line, next, @lexer.ascii_word), Some("quote"))
    Some('/') if self.config.slash_comments && line.get(next) == Some('/') =>
      (line.length(), Some("comment"))
    Some('0'..<='9' as digit) =>
      (number_end(line, next, digit == '0'), Some("number"))
    Some(c) if "+-*&%=<>!?|@.~:".contains_code_unit(c) =>
      (next, Some("operator"))
    Some(c) if @lexer.ascii_word(c) || c >= 0xa1 => {
      // The full non-ASCII continuation range includes both surrogate halves.
      let end = @lexer.take_while(line, next, u => {
        @lexer.ascii_word(u) || u >= 0xa1
      })
      (end, Some(self.config.words.get(current(end)).unwrap_or("variable")))
    }
    None if pos >= line.length() =>
      // The JS identifier regexp tests true for undefined at end of line.
      (pos, Some(self.config.words.get(current(pos)).unwrap_or("variable")))
    _ => (next, None)
  }
}

///|
/// Highlight a line, retaining nested-comment, quoted-string and long-string state.
///
/// ```mbt check
/// test {
///   let state = @mllike.State::new(dialect=FSharp)
///   assert_eq(state.tokenize_line("// comment")[0].style, Some("comment"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, end => line[pos:end].to_owned())
  }).collect()
}

///|
/// Return one array of scalar-aligned UTF-16 spans per input line.
/// The standalone highlighter defaults to OCaml.
///
/// ```mbt check
/// test {
///   assert_eq(@mllike.tokenize("int")[0][0].style, Some("type"))
/// }
/// ```
pub fn tokenize(
  text : String,
  dialect~ : Dialect = OCaml,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(dialect~)
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Create a fresh scanner for the vocabulary supplied by a mode registration.
pub fn State::from_options(extra_words : Json?, slash_comments : Bool) -> State {
  { config: Config::new(extra_words, slash_comments), context: Base, }
}

///|
pub fn State::hint_words(self : State) -> Iter[String] {
  self.config.words.keys()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}
