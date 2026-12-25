///|
priv enum Word {
  Operator
  SkipIndent
  Do
  Open
  Middle
  End
  Close
  Keyword
  Atom
  Known
  Builtin
  Comment
}

///|
priv struct Vocabulary {
  words : Map[String, Word]
  members : Set[String]
  max_length : Int32
}

///|
fn vocabulary(asp : Bool) -> Vocabulary {
  let words = Map([])
  let names = Set([])
  let mut max_length = 0
  let add = (entries : Array[String], kind : Word) => {
    for word in entries {
      words[word] = kind
      max_length = max_length.max(word.length())
    }
  }
  // Install overlapping groups in reverse order of the upstream tests.
  add(objects, Known)
  if asp {
    add(asp_objects, Known)
  }
  add(builtins, Builtin)
  for name in members {
    names.insert(name)
  }
  add(members, Known)
  if asp {
    for name in asp_members {
      names.insert(name)
    }
    add(asp_members, Known)
  }
  add(atoms, Atom)
  add(keywords, Keyword)
  add(closing, Close)
  add(middle, Middle)
  add(opening, Open)
  add(operators, Operator)
  words["do"] = Do
  words["end"] = End
  words["exit"] = SkipIndent
  words["rem"] = Comment
  { words, members: names, max_length, }
}

///|
let plain_words : Vocabulary = vocabulary(false)

///|
let asp_words : Vocabulary = vocabulary(true)

///|
struct State {
  vocab : Vocabulary
  indent_unit : Int32
  errors : Bool
  mut delimiter : String?
  mut depth : Int32
  mut after_do : Bool
}

///|
/// Start a VBScript document, optionally recognizing Classic ASP objects and members.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(
  indent_unit~ : Int32 = 2,
  is_asp~ : Bool = false,
  single_line_string_errors~ : Bool = false,
) -> State {
  {
    vocab: if is_asp {
      asp_words
    } else {
      plain_words
    },
    indent_unit,
    errors: single_line_string_errors,
    delimiter: None,
    depth: 0,
    after_do: false,
  }
}

///|
fn phrase(line : String, i : Int32, text : String) -> Bool {
  let end = i + text.length()
  guard end <= line.length() &&
    !(line.get(end) is Some(c) && @lexer.ascii_word(c)) else {
    return false
  }
  for j in 0..<text.length() {
    let c = line[i + j]
    guard c == text[j] ||
      (c is ('A'..<='Z') && c.to_int() + 32 == text[j].to_int()) else {
      return false
    }
  }
  true
}

///|
fn State::word(self : State, line : String, i : Int32) -> (Int32, Word?) {
  let end = @basic.ident_end(line, i)
  guard end > i && end - i <= self.vocab.max_length else { return (end, None) }
  let word = line[i:end].to_owned().to_lower()
  if word == "on" {
    if phrase(line, end, " error resume next") {
      return (end + 18, Some(SkipIndent))
    }
    if phrase(line, end, " error goto 0") {
      return (end + 13, Some(Keyword))
    }
  } else if word == "option" && phrase(line, end, " explicit") {
    return (end + 9, Some(Keyword))
  }
  (end, self.vocab.words.get(word))
}

///|
fn script_number(s : @basic.Cursor, i : Int32) -> Bool {
  let line = s.line
  let start = if line.get(i) == Some('&') &&
    line.get(i + 1) is Some('H' | 'h' | 'O' | 'o') {
    i + 2
  } else {
    i
  }
  guard line.get(start) is Some('0'..<='9' | '.') else { return false }
  let end = s.dotted_digits_end(start)
  guard !(line.get(end) is Some('a'..<='z' | 'A'..<='Z' | '_')) else {
    return false
  }
  s.number(float_suffix=false)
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
  let i = s.index()
  if script_number(s, i) {
    return Some("number")
  }
  if s.literal("\"") {
    let d = s.current().to_owned()
    self.delimiter = Some(d)
    return self.string(s, d)
  }
  let c = s.line.get(i)
  let next = s.line.get(i + 1)
  if (c == Some('<') && next is Some('>' | '=')) ||
    (c == Some('>') && next == Some('=')) {
    s.pos += 2
    return Some("operator")
  }
  if c is Some('+' | '-' | '*' | '/' | '&' | '\\' | '^' | '<' | '>' | '=') {
    s.pos += 1
    return Some("operator")
  }
  if c is Some('.' | ',') {
    s.pos += 1
    return None
  }
  if c is Some('(' | ')') {
    s.pos += 1
    return Some("bracket")
  }
  if c is Some('A'..<='Z' | 'a'..<='z') {
    let (end, kind) = self.word(s.line, i)
    s.pos += end - i
    match kind {
      None => return Some("variable")
      Some(Comment) => {
        s.pos = s.line.length()
        return Some("comment")
      }
      Some(Operator) => return Some("operator")
      Some(Atom) => return Some("atom")
      Some(Known) => return Some("variable-2")
      Some(Builtin) => return Some("builtin")
      Some(SkipIndent) => self.after_do = true
      Some(Do) => {
        self.depth += 1
        self.after_do = true
      }
      Some(Open | Close) =>
        if self.after_do {
          self.after_do = false
        } else if kind is Some(Open) {
          self.depth += 1
        } else {
          self.depth -= 1
        }
      Some(End) => self.depth -= 2
      _ => ()
    }
    return Some("keyword")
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
  guard s.current() == "." else { return style }
  let style_after_dot = self.token(s)
  match style_after_dot {
    Some("variable" | "keyword" | "builtin" | "variable-2") => {
      let current = s.current()
      if style_after_dot == Some("variable-2") ||
        (
          current.length() > 1 &&
          current.length() - 1 <= self.vocab.max_length &&
          self.vocab.members.contains(current[1:].to_owned())
        ) {
        Some("variable-2")
      } else {
        Some("variable")
      }
    }
    _ => Some("error")
  }
}

///|
/// Return the editor's indentation hint for the next line.
pub fn State::indent(self : State, after : String) -> Int32 {
  let first = @tokenizer.whitespace_end(after, 0)
  if self.word(after, first).1 is Some(Close | End | Middle) {
    self.indent_unit * (self.depth - 1)
  } else {
    self.depth.max(0) * self.indent_unit
  }
}

///|
/// Tokenize a line at Unicode scalar boundaries using UTF-16 offsets.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @vbscript.State::new().tokenize_line("Dim x")[0].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  let c = @basic.Cursor::new(line)
  @lexer.spans_from_code_units(line, pos => {
    c.start = pos
    c.pos = pos
    let k = self.read(c, pos == 0)
    (c.pos, k)
  })
}

///|
/// Tokenize a document using an optional Classic ASP vocabulary.
pub fn tokenize(
  text : String,
  is_asp~ : Bool = false,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new(is_asp~)
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
