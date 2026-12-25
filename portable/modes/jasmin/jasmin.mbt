// Jasmin, a language for high-assurance cryptography. The tokens are those of
// its compiler's lexer (compiler/src/lexer.mll): nested block comments,
// annotations `#[…]`, intrinsics `#NAME`, and size casts such as `(64u)x`.

///|
/// What the next name is.
priv enum Name {
  Use
  /// Right after `fn` or `namespace`.
  Definition
  /// After `param` or `type`, past the type.
  Constant
}

///|
/// The scanner's state between two tokens of a document.
struct State {
  indent_unit : Int32
  mut comment : Int32
  mut quoted : Bool
  /// Depth of brackets in an annotation, `#[…]`.
  mut annotation : Int32
  mut name : Name
  /// Closing brackets to come, with the indentation of what they contain.
  brackets : Array[(UInt16, Int32)]
}

///|
/// The state at the start of a document.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  {
    indent_unit,
    comment: 0,
    quoted: false,
    annotation: 0,
    name: Use,
    brackets: [],
  }
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, brackets: self.brackets.copy(), }
}

///|
fn word_style(word : String) -> String? {
  match word {
    "assert"
    | "const"
    | "downto"
    | "else"
    | "exec"
    | "export"
    | "fn"
    | "for"
    | "from"
    | "global"
    | "if"
    | "inline"
    | "mut"
    | "namespace"
    | "param"
    | "ptr"
    | "reg"
    | "require"
    | "return"
    | "stack"
    | "to"
    | "type"
    | "while" => Some("keyword")
    "bool"
    | "int"
    | "sint"
    | "uint"
    | "u8"
    | "u16"
    | "u32"
    | "u64"
    | "u128"
    | "u256"
    | "ui8"
    | "ui16"
    | "ui32"
    | "ui64"
    | "ui128"
    | "ui256"
    | "si8"
    | "si16"
    | "si32"
    | "si64"
    | "si128"
    | "si256" => Some("type")
    "true" | "false" => Some("atom")
    "ArrayInit" => Some("builtin")
    _ => None
  }
}

///|
fn letter(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
/// Digits of a base, with `_` between them.
fn digits_end(line : String, pos : Int32, digit : (UInt16) -> Bool) -> Int32 {
  let mut end = @lexer.take_while(line, pos, digit)
  while end > pos && line.get(end) == Some('_') {
    let next = @lexer.take_while(line, end, c => c == '_')
    let more = @lexer.take_while(line, next, digit)
    guard more > next else { break }
    end = more
  }
  end
}

///|
/// A number, or a size cast: `64u`, `32si`, or a vector size like `4u32`.
fn number_end(line : String, pos : Int32) -> (Int32, String) {
  if line[pos] == '0' {
    let digits = pos + 2
    let end = match line.get(pos + 1) {
      Some('x' | 'X') =>
        digits_end(line, digits, c => {
          c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
        })
      Some('o' | 'O') => digits_end(line, digits, c => c is ('0'..<='7'))
      Some('b' | 'B') => digits_end(line, digits, c => c is ('0' | '1'))
      _ => digits
    }
    if end > digits {
      return (end, "number")
    }
  }
  let end = digits_end(line, pos, c => c is ('0'..<='9'))
  if line.get(end) is Some('u' | 's') {
    let size = line[pos:end]
    let lanes = @lexer.take_while(line, end + 1, c => c is ('0'..<='9'))
    if size is ("2" | "4" | "8" | "16" | "32") &&
      line[end + 1:lanes]
      is ("1" | "2" | "4" | "8" | "16" | "32" | "64" | "128") {
      return (lanes, "type")
    }
    if size is ("8" | "16" | "32" | "64" | "128" | "256") {
      return (
        end + (if line.get(end + 1) == Some('i') { 2 } else { 1 }),
        "type",
      )
    }
  }
  (end, "number")
}

///|
/// Operators, whose comparisons, shifts and divisions take a sign (`<s`,
/// `>>s`, `/u`), and assignments made from them (`+=`, `<<r=`).
fn operator_end(line : String, pos : Int32) -> Int32 {
  let c = line[pos]
  let next = line.get(pos + 1)
  let end = match (c, next) {
    ('-', Some('>')) | (':', Some(':')) | ('=', Some('=')) => return pos + 2
    ('&', Some('&')) | ('|', Some('|')) => pos + 2
    ('<', Some('<')) | ('>', Some('>')) => {
      let sign = line.get(pos + 2)
      if sign == Some('r') || (c == '>' && sign is Some('s' | 'u')) {
        pos + 3
      } else {
        pos + 2
      }
    }
    ('<' | '>', _) => {
      let end = if next == Some('=') { pos + 2 } else { pos + 1 }
      return if line.get(end) is Some('s' | 'u') { end + 1 } else { end }
    }
    ('/' | '%', Some('s' | 'u')) => pos + 2
    _ => pos + 1
  }
  if c is ('=' | '?' | ':') || line.get(end) != Some('=') {
    end
  } else {
    end + 1
  }
}

///|
/// Read a string from `pos`, after its opening quote. It may span lines.
fn State::string(self : State, line : String, pos : Int32) -> Int32 {
  self.quoted = true
  for i = pos; i < line.length(); {
    match line[i] {
      '"' => {
        self.quoted = false
        return i + 1
      }
      '\\' => continue i + 2
      _ => continue i + 1
    }
  }
  line.length()
}

///|
fn State::comment(self : State, line : String, pos : Int32) -> Int32 {
  let mut i = pos
  while i < line.length() {
    match (line[i], line.get(i + 1)) {
      ('*', Some('/')) => {
        self.comment -= 1
        i += 2
        guard self.comment > 0 else { break }
      }
      ('/', Some('*')) => {
        self.comment += 1
        i += 2
      }
      _ => i += 1
    }
  }
  i
}

///|
fn State::word(self : State, line : String, pos : Int32) -> (Int32, String) {
  let end = @lexer.take_while(line, pos, @lexer.ascii_word)
  let word = line.unsafe_view(start=pos, end~).to_owned()
  if pos > 0 && line[pos - 1] == '.' {
    return (end, "property")
  }
  if word_style(word) is Some(style) {
    match word {
      "fn" | "namespace" => self.name = Definition
      "param" | "type" => self.name = Constant
      _ => ()
    }
    return (end, style)
  }
  match self.name {
    // The size of an array type, `param u8[N] X`, is not the name.
    Constant if self.brackets.last() is Some((']', _)) => ()
    Constant | Definition => {
      self.name = Use
      return (end, "def")
    }
    Use => ()
  }
  (end, "variable")
}

///|
/// Read one token at `pos`, a UTF-16 offset, and return its end and its
/// CodeMirror style. `indentation` is that of the line.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  indentation : () -> Int32,
) -> (Int32, String?) {
  guard pos >= 0 && pos < line.length() else { return (pos + 1, None) }
  if self.quoted {
    return (self.string(line, pos), Some("string"))
  }
  if self.comment > 0 {
    return (self.comment(line, pos), Some("comment"))
  }
  let c = line[pos]
  let next = line.get(pos + 1)
  if @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if c == '/' && next == Some('/') {
    return (line.length(), Some("comment"))
  }
  if c == '/' && next == Some('*') {
    self.comment = 1
    return (self.comment(line, pos + 2), Some("comment"))
  }
  if c == '"' {
    return (self.string(line, pos + 1), Some("string"))
  }
  if self.annotation > 0 {
    let end = match c {
      '[' => {
        self.annotation += 1
        pos + 1
      }
      ']' => {
        self.annotation -= 1
        pos + 1
      }
      _ =>
        @lexer.take_while(line, pos + 1, c => !(c is ('"' | '[' | ']' | '/')))
    }
    return (end, Some("meta"))
  }
  if c == '#' {
    if next == Some('[') {
      self.annotation = 1
      return (pos + 2, Some("meta"))
    }
    let end = @lexer.take_while(line, pos + 1, @lexer.ascii_word)
    let word = line[pos + 1:end]
    return (
      end,
      Some(
        if word is ("aligned" | "unaligned") {
          "keyword"
        } else {
          "builtin"
        },
      ),
    )
  }
  if letter(c) {
    let (end, style) = self.word(line, pos)
    return (end, Some(style))
  }
  if c is ('0'..<='9') {
    let (end, style) = number_end(line, pos)
    return (end, Some(style))
  }
  match c {
    '(' | '[' | '{' => {
      let close : UInt16 = match c {
        '(' => ')'
        '[' => ']'
        _ => '}'
      }
      self.brackets.push((close, indentation() + self.indent_unit))
      (pos + 1, None)
    }
    ')' | ']' | '}' => {
      if self.brackets.search_by(b => b.0 == c) is Some(_) {
        while self.brackets.pop() is Some((close, _)) {
          if close == c {
            break
          }
        }
      }
      (pos + 1, None)
    }
    '<'
    | '>'
    | '='
    | '!'
    | '+'
    | '-'
    | '*'
    | '/'
    | '%'
    | '|'
    | '&'
    | '^'
    | '?'
    | ':' => {
      if c == '=' {
        self.name = Use
      }
      (operator_end(line, pos), Some("operator"))
    }
    ';' => {
      self.name = Use
      (pos + 1, None)
    }
    ',' | '.' => (pos + 1, None)
    // The lexer rejects other characters outside comments and strings.
    _ => {
      let pair = c is (0xD800..<=0xDBFF) &&
        next is Some(low) &&
        low is (0xDC00..<=0xDFFF)
      (pos + (if pair { 2 } else { 1 }), Some("error"))
    }
  }
}

///|
/// The column for a line whose text (without its leading blanks) is `after`.
/// `None` in comments, strings and annotations, which keep their indentation.
pub fn State::indent(self : State, after : String) -> Int32? {
  guard self.comment == 0 && !self.quoted && self.annotation == 0 else {
    return None
  }
  let mut depth = self.brackets.length()
  let first = after.get(0)
  if first is Some(')' | ']' | '}') && depth > 0 {
    depth -= 1
    let opener = self.brackets[depth].1 - self.indent_unit
    return Some(opener.max(0))
  }
  Some(self.brackets.get(depth - 1).map(b => b.1).unwrap_or(0))
}

///|
/// Highlight a line. The state carries nested comments, strings, annotations
/// and open brackets to the next line.
///
/// ```mbt check
/// test {
///   let state = @jasmin.State::new()
///   assert_eq(state.tokenize_line("/* one /* two */")[0].style, Some("comment"))
///   assert_eq(state.tokenize_line("three */ fn f")[2].style, Some("keyword"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  @lexer.spans_from_code_units(line, pos => {
    self.read_token(line, pos, () => source.indentation())
  })
}

///|
/// Highlight a document: one array of UTF-16 spans per line.
///
/// ```mbt check
/// test {
///   let line = @jasmin.tokenize("export fn f(reg u64 x)")[0]
///   assert_eq(line[0].style, Some("keyword"))
///   assert_eq(line[4].style, Some("def"))
/// }
/// ```
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}
