///|
/// Word classes and their styles, in the order the original tests them.
let classes : Array[(String, String)] = [
  ("keywords", "keyword"),
  ("builtin", "builtin"),
  ("timerOps", "def timerOps"),
  ("configOps", "def configOps"),
  ("verdictOps", "def verdictOps"),
  ("portOps", "def portOps"),
  ("sutOps", "def sutOps"),
  ("functionOps", "def functionOps"),
  ("verdictConsts", "string verdictConsts"),
  ("booleanConsts", "string booleanConsts"),
  ("otherConsts", "string otherConsts"),
  ("types", "builtin types"),
  ("visibilityModifiers", "builtin visibilityModifiers"),
  ("templateMatch", "atom templateMatch"),
]

///|
priv struct Config {
  styles : Map[String, String]
  longest : Int32
  multiline : Bool
}

///|
fn config(get : (String) -> Json?, multiline : Bool) -> Config {
  let styles : Map[String, String] = Map([])
  let mut longest = 0
  for entry in classes {
    let (name, style) = entry
    if get(name) is Some(Object(items)) {
      for word, _ in items {
        if !styles.contains(word) {
          styles[word] = style
          longest = longest.max(word.length())
        }
      }
    }
  }
  { styles, longest, multiline, }
}

///|
let standard : Config = {
  let spec = @json.parse(mime_specs[0].1) catch {
    _ => abort("invalid built-in TTCN MIME")
  }
  guard spec is Object(options) else { abort("invalid built-in TTCN MIME") }
  config(key => options.get(key), options.get("multiLineStrings") is Some(True))
}

///|
priv enum Phase {
  Base
  Comment
  Quoted(UInt16)
}

///|
pub struct State {
  priv conf : Config
  priv mut phase : Phase
}

///|
/// Start a TTCN-3 source document using the standard text/x-ttcn word classes.
pub fn State::new() -> State {
  { conf: standard, phase: Base, }
}

///|
fn operator(c : UInt16) -> Bool {
  c is ('+' | '-' | '*' | '&' | '@' | '=' | '<' | '>' | '!' | '/')
}

///|
fn State::quoted(
  self : State,
  line : String,
  pos : Int32,
  q : UInt16,
) -> (Int32, String?) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == q && !escaped {
      self.phase = Base
      let end = if line.get(i + 1) is Some('b' | 'B' | 'h' | 'H' | 'o' | 'O') {
        i + 2
      } else {
        i + 1
      }
      return (end, Some("string"))
    }
    escaped = !escaped && c == '\\'
  }
  self.phase = if self.conf.multiline || escaped { Quoted(q) } else { Base }
  (line.length().max(pos), Some("string"))
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> (Int32, String?) {
  if pos < 0 {
    return (pos + 1, Some("comment"))
  }
  if pos < line.length() &&
    line.unsafe_view(start=pos, end=line.length()).find("*/") is Some(delta) {
    self.phase = Base
    return (pos + delta + 2, Some("comment"))
  }
  self.phase = Comment
  (line.length().max(pos), Some("comment"))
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
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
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
  let next = if pos < line.length() { pos + 1 } else { pos }
  match ch {
    Some('"' | '\'' as q) => return self.quoted(line, next, q)
    Some('[' | ']' | '{' | '}' | '(' | ')' | ',' | ';' | '\\' | ':' | '?' | '.') =>
      return (next, Some("punctuation"))
    Some('#') => return (line.length(), Some("atom preprocessor"))
    Some('%') =>
      return (
        @lexer.take_while(line, next, @lexer.ascii_word),
        Some("atom ttcn3Macros"),
      )
    Some('0'..<='9') =>
      return (
        @lexer.take_while(line, next, c => @lexer.ascii_word(c) || c == '.'),
        Some("number"),
      )
    Some('/') if line.get(next) == Some('*') =>
      return self.comment(line, next + 1)
    Some('/') if line.get(next) == Some('/') =>
      return (line.length(), Some("comment"))
    Some(c) if operator(c) => {
      if c == '@' {
        let rest = line.unsafe_view(start=next, end=line.length())
        for w in ["try", "catch", "lazy"] {
          if rest.has_prefix(w[:]) {
            return (next + w.length(), Some("keyword"))
          }
        }
      }
      return (@lexer.take_while(line, next, operator), Some("operator"))
    }
    _ => ()
  }
  let end = if next >= 0 && next < line.length() {
    @lexer.take_while(line, next, c => {
      @lexer.ascii_word(c) || c == '$' || c.to_int() >= 0xa1
    })
  } else {
    next
  }
  let from = offset(line, start)
  let till = offset(line, end).max(from)
  let style = if till - from <= self.conf.longest {
    self.conf.styles
    .get(line.unsafe_view(start=from, end=till).to_owned())
    .unwrap_or("variable")
  } else {
    "variable"
  }
  (end, Some(style))
}

///|
/// Highlight a TTCN line and retain multiline comments and quoted literals.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => self.read(line, pos, pos))
}

///|
/// Highlight a TTCN-3 document with line-relative UTF-16 offsets.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
