///|
let opening_keywords : Array[String] = [
  "class", "module", "sub", "enum", "select", "while", "if", "function", "get", "set",
  "property", "try", "structure", "synclock", "using", "with",
]

///|
let middle_keywords : Array[String] = [
  "else", "elseif", "case", "catch", "finally",
]

///|
let end_keywords : Array[String] = ["next", "loop"]

///|
let operator_keywords : Array[String] = [
  "and", "andalso", "or", "orelse", "xor", "in", "not", "is", "isnot", "like",
]

///|
priv enum Word {
  Operator
  Do
  Open
  Middle
  End
  Close
  Keyword
}

///|
let words : Map[String, Word] = {
  let m = Map([])
  for
    (entries, kind) in [
      (common_types, Keyword),
      (common_keywords, Keyword),
      (end_keywords, Close),
      (middle_keywords, Middle),
      (opening_keywords, Open),
      (operator_keywords, Operator),
    ] {
    for word in entries {
      m[word] = kind
    }
  }
  m["end"] = End
  m["do"] = Do
  m
}

///|
let max_word : Int32 = words.keys().fold(init=0, (n, w) => n.max(w.length()))

///|
struct State {
  indent_unit : Int32
  errors : Bool
  mut delimiter : String?
  mut depth : Int32
  mut after_do : Bool
}

///|
/// Start a Visual Basic document with the editor's string error option.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  single_line_string_errors~ : Bool = false,
) -> State {
  {
    indent_unit,
    errors: single_line_string_errors,
    delimiter: None,
    depth: 0,
    after_do: false,
  }
}

///|
fn lookup(line : String, i : Int32, end : Int32) -> Word? {
  if end == i || end - i > max_word {
    None
  } else {
    words.get(line[i:end].to_owned().to_lower())
  }
}

///|
fn State::string(self : State, s : @basic.Cursor, d : String) -> String? {
  if s.finish_string(d) {
    self.delimiter = None
  } else if d.length() == 1 {
    if self.errors {
      return Some("error")
    }
    self.delimiter = None
  }
  Some("string")
}

///|
fn State::token(self : State, s : @basic.Cursor) -> String? {
  if self.delimiter is Some(d) {
    return self.string(s, d)
  }
  if s.eat_space() {
    return None
  }
  if s.line.get(s.pos) == Some('\'') {
    s.pos = s.line.length()
    return Some("comment")
  }
  if s.number() {
    return Some("number")
  }
  if s.literal("\"") {
    let d = s.current().to_owned()
    self.delimiter = Some(d)
    return self.string(s, d)
  }
  let i = s.index()
  let c = s.line.get(i)
  let next = s.line.get(i + 1)
  if c is Some('/' | '<' | '>' | '*' as op) &&
    next == Some(op) &&
    s.line.get(i + 2) == Some('=') {
    s.pos += 3
    return None
  }
  if c is Some('+' | '-' | '*' | '%' | '/' | '&' | '|' | '^') &&
    next == Some('=') {
    s.pos += 2
    return None
  }
  if (c == Some('=') && next == Some('=')) ||
    (c == Some('<') && next is Some('>' | '=' | '<')) ||
    (c == Some('>') && next is Some('=' | '>')) ||
    (c is Some('/' | '*' as op) && next == Some(op)) {
    s.pos += 2
    return Some("operator")
  }
  if c
    is Some(
      '+'
      | '-'
      | '*'
      | '/'
      | '%'
      | '&'
      | '\\'
      | '|'
      | '^'
      | '~'
      | '<'
      | '>'
      | '!',
    ) {
    s.pos += 1
    return Some("operator")
  }
  if c
    is Some(
      '('
      | ')'
      | '['
      | ']'
      | '{'
      | '}'
      | '@'
      | ','
      | ':'
      | '`'
      | '='
      | ';'
      | '.',
    ) {
    s.pos += 1
    return None
  }
  if c is Some('A'..<='Z' | 'a'..<='z' | '_' | '#') {
    let end = @basic.ident_end(s.line, if c == Some('#') { i + 1 } else { i })
    if lookup(s.line, i, end) is Some(kind) {
      s.pos += end - i
      match kind {
        Do => {
          self.depth += 1
          self.after_do = true
        }
        Open =>
          if self.after_do {
            self.after_do = false
          } else {
            self.depth += 1
          }
        End => self.depth -= 2
        Close => self.depth -= 1
        Operator => return Some("operator")
        _ => ()
      }
      return Some("keyword")
    }
    if c != Some('#') {
      s.pos += end - i
      return Some("variable")
    }
  }
  if s.pos < s.line.length() {
    s.pos += 1
  }
  Some("error")
}

///|
/// Read a single token at the host cursor.
pub fn State::read(self : State, s : @basic.Cursor, sol : Bool) -> String? {
  if sol {
    self.after_do = false
  }
  let style = self.token(s)
  let current = s.current()
  if current == "." {
    return if self.token(s) == Some("variable") {
      Some("variable")
    } else {
      Some("error")
    }
  }
  if current.length() > 0 && current.length() <= 3 {
    if "[({"[:].contains(current) {
      self.depth += 1
    }
    if "])}"[:].contains(current) {
      self.depth -= 1
    }
  }
  style
}

///|
/// Return the editor's indentation hint before the supplied text.
pub fn State::indent(self : State, after : String) -> Int32 {
  let first = @tokenizer.whitespace_end(after, 0)
  let end = @basic.ident_end(after, first)
  if lookup(after, first, end) is Some(Close | End | Middle) {
    return self.indent_unit * (self.depth - 1)
  }
  self.depth.max(0) * self.indent_unit
}

///|
/// Highlight one source line, retaining string and block state. Spans use
/// half-open UTF-16 offsets at complete Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(@vb.State::new().tokenize_line("Dim x")[0].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let s = @basic.Cursor::new(line)
  @lexer.spans_from_code_units(line, pos => {
    s.start = pos
    s.pos = pos
    let style = self.read(s, pos == 0)
    (s.pos, style)
  })
}

///|
/// Highlight a document, preserving blank and trailing lines.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let st = State::new()
  @tokenizer.lines(text).map(line => st.tokenize_line(line)).collect()
}
