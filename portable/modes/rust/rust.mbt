///|
priv enum Phase {
  Code
  StringLiteral
  Raw
  RawHash
  Comment
}

///|
struct State {
  mut phase : Phase
  pending : Array[(Int32, String?)]
  indents : Array[Int32]
  indent_unit : Int32
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  { phase: Code, pending: [], indents: [], indent_unit, }
}

///|
fn word_style(word : String) -> String? {
  match word {
    "abstract"
    | "alignof"
    | "as"
    | "async"
    | "await"
    | "box"
    | "break"
    | "continue"
    | "const"
    | "crate"
    | "do"
    | "dyn"
    | "else"
    | "enum"
    | "extern"
    | "fn"
    | "for"
    | "final"
    | "if"
    | "impl"
    | "in"
    | "loop"
    | "macro"
    | "match"
    | "mod"
    | "move"
    | "offsetof"
    | "override"
    | "priv"
    | "proc"
    | "pub"
    | "pure"
    | "ref"
    | "return"
    | "self"
    | "sizeof"
    | "static"
    | "struct"
    | "super"
    | "trait"
    | "type"
    | "typeof"
    | "union"
    | "unsafe"
    | "unsized"
    | "use"
    | "virtual"
    | "where"
    | "while"
    | "yield" => Some("keyword")
    "Self"
    | "isize"
    | "usize"
    | "char"
    | "bool"
    | "u8"
    | "u16"
    | "u32"
    | "u64"
    | "f16"
    | "f32"
    | "f64"
    | "i8"
    | "i16"
    | "i32"
    | "i64"
    | "str"
    | "Option" => Some("atom")
    "true" | "false" | "Some" | "None" | "Ok" | "Err" => Some("builtin")
    _ => None
  }
}

///|
fn ident(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z' | '_')
}

///|
fn dot(c : UInt16) -> Bool {
  !(c is ('\r' | '\n' | 0x2028 | 0x2029))
}

///|
fn number_size(text : StringView) -> Int32 {
  lexmatch text with longest {
    (
      re"^[0-9][0-9_]*(?:[Ee][+\-]?[0-9_]+|\.[0-9_]+(?:[Ee][+\-]?[0-9_]+)?)(?:f32|f64)?" as v,
      after=_,
    ) => v.length()
    (
      re"^(?:0b[01_]+|0o[0-7_]+|0x[0-9a-fA-F_]+|[0-9][0-9_]*)(?:u8|u16|u32|u64|i8|i16|i32|i64|isize|usize)?" as v,
      after=_,
    ) => v.length()
    _ => 1
  }
}

///|
fn hex(c : UInt16) -> Bool {
  c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
}

///|
fn character_end(line : String, start : Int32, byte : Bool) -> Int32? {
  let i = start + 1
  guard line.get(i) is Some(c) else { return None }
  if c != '\'' && (byte || c != '\\') && line.get(i + 1) == Some('\'') {
    return Some(i + 2)
  }
  guard c == '\\' && line.get(i + 1) is Some(esc) else { return None }
  let closing = match esc {
    'n' | 'r' | 't' | '0' | '\'' => i + 2
    '"' if !byte => i + 2
    '\\' if byte => i + 2
    'x' if line.get(i + 2) is Some(a) &&
      hex(a) &&
      line.get(i + 3) is Some(b) &&
      hex(b) => i + 4
    'u' if !byte &&
      line.get(i + 2) == Some('{') &&
      i + 9 < line.length() &&
      line[i + 9] == '}' => {
      for h in (i + 3)..<(i + 9) {
        if !hex(line[h]) {
          return None
        }
      }
      i + 10
    }
    _ => return None
  }
  if line.get(closing) == Some('\'') {
    Some(closing + 1)
  } else {
    None
  }
}

///|
fn State::word(self : State, line : String, pos : Int32) -> (Int32, String?) {
  let end = @lexer.take_while(line, pos + 1, @lexer.ascii_word)
  let word = line.unsafe_view(start=pos, end~).to_owned()
  if word is ("let" | "fn" | "enum" | "mod" | "struct" | "type" | "union") {
    let mut keyword_end = end
    let mut id = @tokenizer.whitespace_end(line, end)
    if word == "let" &&
      id > end &&
      line.unsafe_view(start=id, end=line.length()).has_prefix("mut") {
      let next = @tokenizer.whitespace_end(line, id + 3)
      if next > id + 3 && line.get(next) is Some(c) && ident(c) {
        keyword_end = id + 3
        id = next
      }
    }
    if id > keyword_end && line.get(id) is Some(c) && ident(c) {
      self.pending.push((id - keyword_end, None))
      self.pending.push(
        (@lexer.take_while(line, id + 1, @lexer.ascii_word) - id, Some("def")),
      )
      return (keyword_end, Some("keyword"))
    }
  }
  if word_style(word) is Some(style) {
    return (end, Some(style))
  }
  if line.get(end) == Some('!') {
    (end + 1, Some("variable-3"))
  } else {
    (end, Some("variable"))
  }
}

///|
fn metadata_end(line : String, pos : Int32) -> Int32? {
  let bracket = if line.get(pos + 1) == Some('!') { pos + 2 } else { pos + 1 }
  guard line.get(bracket) == Some('[') else { return None }
  let mut start = bracket + 1
  let mut size = 64
  let mut last = None
  // Search bounded chunks: a nearby line separator must prevent a short
  // attribute from repeatedly searching a large unrelated string after it.
  while start < line.length() {
    let limit = start + size.min(line.length() - start)
    let chunk = line.unsafe_view(start~, end=limit).to_owned()
    let mut stop = chunk.length()
    for separator in [('\r' : UInt16), '\n', 0x2028, 0x2029] {
      if chunk.find_code_unit(separator) is Some(i) {
        stop = stop.min(i)
      }
    }
    if chunk.unsafe_view(start=0, end=stop).rev_find_code_unit(']') is Some(i) {
      last = Some(start + i + 1)
    }
    if stop < chunk.length() {
      break
    }
    start = limit
    size = size.min(32768) * 2
  }
  last
}

///|
fn op(c : UInt16) -> Bool {
  c is ('-' | '+' | '/' | '*' | '=' | '<' | '>' | '!')
}

///|
fn State::code(
  self : State,
  line : String,
  pos : Int32,
  indent : () -> Int32,
) -> (Int32, String?) {
  let c = line[pos]
  let start = if c == 'b' { pos + 1 } else { pos }
  if line.get(start) == Some('"') {
    self.phase = StringLiteral
    return (start + 1, Some("string"))
  }
  if line.get(start) == Some('r') {
    let quote = @lexer.take_while(line, start + 1, c => c == '#')
    if line.get(quote) == Some('"') {
      self.phase = if quote > start + 1 { RawHash } else { Raw }
      return (quote + 1, Some("string"))
    }
  }
  if line.get(start) == Some('\'') &&
    character_end(line, start, c == 'b') is Some(end) {
    return (end, Some("string-2"))
  }
  if c is ('0'..<='9') {
    return (
      pos + number_size(line.unsafe_view(start=pos, end=line.length())),
      Some("number"),
    )
  }
  if ident(c) {
    return self.word(line, pos)
  }
  if c == '#' && metadata_end(line, pos) is Some(end) {
    return (end, Some("meta"))
  }
  if c == '/' {
    match line.get(pos + 1) {
      Some('/') =>
        return (@lexer.take_while(line, pos + 2, dot), Some("comment"))
      Some('*') => {
        self.phase = Comment
        return (pos + 2, Some("comment"))
      }
      _ => ()
    }
  }
  if op(c) {
    return (@lexer.take_while(line, pos + 1, op), Some("operator"))
  }
  if c is ('{' | '[' | '(') {
    self.indents.push(indent() + self.indent_unit)
  } else if c is ('}' | ']' | ')') {
    ignore(self.indents.pop())
  }
  (pos + 1, None)
}

///|
fn State::literal(self : State, line : String, pos : Int32) -> (Int32, String?) {
  let quoted = self.phase is StringLiteral
  let raw_hash = self.phase is RawHash
  if line[pos] == '"' && (!raw_hash || line.get(pos + 1) == Some('#')) {
    self.phase = Code
    return (
      if raw_hash {
        @lexer.take_while(line, pos + 1, c => c == '#')
      } else {
        pos + 1
      },
      Some("string"),
    )
  }
  if !quoted {
    let rest = line.unsafe_view(start=pos, end=line.length())
    let end = if raw_hash { rest.find("\"#") } else { rest.find_code_unit('"') }
    return (end.map(i => pos + i).unwrap_or(line.length()), Some("string"))
  }
  for i = pos; i < line.length(); {
    let c = line[i]
    if c == '"' {
      break (i, Some("string"))
    }
    if c == '\\' {
      if line.get(i + 1) is Some(next) {
        if !dot(next) {
          // The original nullable string rule stalls before this escape.
          break (if i == pos { pos + 1 } else { i }, Some("string"))
        }
        continue i + 2
      }
    }
    continue i + 1
  } nobreak {
    (line.length(), Some("string"))
  }
}

///|
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  indent : () -> Int32,
) -> (Int32, String?) {
  if !self.pending.is_empty() {
    let (len, style) = self.pending.remove(0)
    return (pos + len, style)
  }
  let from = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  if from == line.length() {
    return match self.phase {
      Code => (if pos < line.length() { pos + 1 } else { pos }, None)
      Comment => (pos, Some("comment"))
      _ => (pos, Some("string"))
    }
  }
  let (end, style) = match self.phase {
    Code => self.code(line, from, indent)
    Comment =>
      for i = from; i < line.length(); i = i + 1 {
        if !dot(line[i]) {
          break (if i == from { from + 1 } else { i }, Some("comment"))
        }
        if line[i] == '*' && line.get(i + 1) == Some('/') {
          self.phase = Code
          break (i + 2, Some("comment"))
        }
      } nobreak {
        (line.length(), Some("comment"))
      }
    _ => self.literal(line, from)
  }
  (pos + end - from, style)
}

///|
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  @lexer.spans_from_code_units(line, pos => {
    self.read_code_unit(line, pos, () => source.indentation())
  })
}

///|
pub fn State::indent(self : State, text_after : String) -> Int32? {
  if self.phase is Comment {
    return None
  }
  let drop = if self.phase is Code {
    @lexer.take_while(text_after, 0, c => c is ('}' | ']' | ')'))
  } else {
    0
  }
  Some(self.indents.get(self.indents.length() - 1 - drop).unwrap_or(0))
}

///|
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(line => s.tokenize_line(line, tab_size~)).collect()
}

///|
/// Name used for the active simple-mode state.
pub fn State::phase_name(self : State) -> String {
  match self.phase {
    Code => "start"
    StringLiteral => "string"
    Raw => "string_raw"
    RawHash => "string_raw_hash"
    Comment => "comment"
  }
}

///|
/// Active indentation columns, from outermost to innermost.
pub fn State::indent_stack(self : State) -> Iter[Int32] {
  self.indents.iter()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, pending: self.pending.copy(), indents: self.indents.copy(), }
}
