// ASN.1 styles from mode/asn.1/asn.1.js. CodeMirror exposes no indentation
// hook for this mode; its lexical continuation consists only of an open quote.

///|
let classes : Array[(String, String)] = [
  ("keywords", "keyword"),
  ("cmipVerbs", "variable cmipVerbs"),
  ("compareTypes", "atom compareTypes"),
  ("status", "comment status"),
  ("tags", "variable-3 tags"),
  ("storage", "builtin storage"),
  ("modifier", "string-2 modifier"),
  ("accessTypes", "atom accessTypes"),
]

///|
fn styles_from_spec(options : Map[String, Json]) -> Map[String, String] {
  let words = Map([])
  for (category, style) in classes {
    if options.get(category) is Some(Object(table)) {
      for key, _ in table {
        if !words.contains(key) {
          words[key] = style
        }
      }
    }
  }
  words
}

///|
let default_styles : Map[String, String] = {
  let data = @json.parse(mime_specs[0].1) catch { _ => Json::null() }
  if data is Object(options) {
    styles_from_spec(options)
  } else {
    Map([])
  }
}

///|
struct State {
  styles : Map[String, String]
  multiline : Bool
  mut quote : UInt16?
}

///|
/// Start with the standard TTCN ASN.1 keywords and multiline strings. Supply
/// a word-style table to replace the standard classes.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  word_styles? : Map[String, String],
  multi_line_strings~ : Bool = true,
) -> State {
  {
    styles: match word_styles {
      Some(words) => words.copy()
      None => default_styles
    },
    multiline: multi_line_strings,
    quote: None,
  }
}

///|
fn State::string_body(
  self : State,
  line : String,
  pos : Int32,
  q : UInt16,
) -> Int32 {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    let u = line[i]
    if u == q && !escaped {
      self.quote = None
      return if line.get(i + 1) is Some('b' | 'B' | 'h' | 'H' | 'o' | 'O') {
        i + 2
      } else {
        i + 1
      }
    }
    escaped = !escaped && u == '\\'
  }
  if !escaped && !self.multiline {
    self.quote = None
  }
  pos.max(line.length())
}

///|
fn word_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '-'
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
  word : (Int32) -> String,
) -> (Int32, String?) {
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if self.quote is Some(q) {
    return (self.string_body(line, pos, q), Some("string"))
  }
  let c = line.get(pos)
  match c {
    Some('"' | '\'' as q) => {
      self.quote = Some(q)
      return (self.string_body(line, pos + 1, q), Some("string"))
    }
    Some('[' | ']' | '(' | ')' | '{' | '}' | ':' | '=' | ',' | ';') =>
      return (pos + 1, Some("punctuation"))
    Some('-') if line.get(pos + 1) == Some('-') =>
      return (line.length(), Some("comment"))
    Some('0'..<='9') =>
      return (
        @lexer.take_while(line, pos + 1, u => @lexer.ascii_word(u) || u == '.'),
        Some("number"),
      )
    Some('|' | '^') =>
      return (
        @lexer.take_while(line, pos + 1, u => u is ('|' | '^')),
        Some("operator"),
      )
    _ => ()
  }
  let first_end = match c {
    Some(u) => pos + width(u)
    None if pos < 0 => pos + 1
    None => pos
  }
  let end = if first_end >= 0 && first_end < line.length() {
    @lexer.take_while(line, first_end, word_char)
  } else {
    first_end
  }
  (end, Some(self.styles.get(word(end)).unwrap_or("variable")))
}

///|
/// Tokenize a physical line, keeping the open string delimiter for subsequent lines.
///
/// ```mbt check
/// test {
///   let s = @asn1.State::new()
///   assert_eq(s.tokenize_line("BEGIN")[0].style, Some("keyword"))
///   assert_eq(s.tokenize_line("'101'H")[0].end, 6)
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read(line, pos, @tokenizer.scalar_width, end => {
      line[pos:end].to_owned()
    })
  }).collect()
}

///|
/// Return scalar-aligned UTF-16 spans relative to each line.
///
/// ```mbt check
/// test {
///   assert_eq(@asn1.tokenize("INTEGER")[0][0].style, Some("builtin storage"))
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let st = State::new()
  @tokenizer.lines(text).map(line => st.tokenize_line(line)).collect()
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
pub fn State::from_options(
  options : Map[String, Json],
  multi_line_strings~ : Bool,
) -> State {
  {
    styles: styles_from_spec(options),
    multiline: multi_line_strings,
    quote: None,
  }
}

///|
pub fn mime_definitions() -> Array[(String, String)] {
  mime_specs.copy()
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  word : (Int32) -> String,
) -> (Int32, String?) {
  self.read(line, pos, _ => 1, word)
}
