///|
priv enum Tok {
  Str(UInt16, Bool)
  Comment
  UntilClosingParen(Ref[Int32])
}

///|
struct State {
  mut prev : String?
  stack : Array[Tok]
}

///|
/// Start a Swift document outside a string or block comment.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { prev: None, stack: [], }
}

///|
priv struct Cursor {
  line : String
  start : Int32
  mut pos : Int32
}

///|
fn index_at(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn Cursor::eat(s : Cursor, c : UInt16) -> Bool {
  if s.line.get(s.pos) == Some(c) {
    s.pos += 1
    true
  } else {
    false
  }
}

///|
fn Cursor::advance(s : Cursor) -> Unit {
  if s.pos < s.line.length() {
    s.pos += 1
  }
}

///|
fn Cursor::match_text(s : Cursor, text : String) -> Bool {
  let i = index_at(s.line, s.pos)
  let n = text.length()
  if index_at(s.line, s.pos + n) - i == n &&
    s.line.unsafe_range_equal(start=i, text, other_start=0, len=n) {
    s.pos += n
    true
  } else {
    false
  }
}

///|
fn Cursor::one_unit(s : Cursor, c : UInt16) -> Bool {
  let a = index_at(s.line, s.start)
  index_at(s.line, s.pos) - a == 1 && s.line[a] == c
}

///|
fn ascii_letter(c : UInt16) -> Bool {
  c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn identifier_end(line : String, from : Int32) -> Int32? {
  if line.get(from) == Some('$') {
    let digits = @lexer.take_while(line, from + 1, c => c is ('0'..<='9'))
    return if digits > from + 1 { Some(digits) } else { None }
  }
  let quoted = line.get(from) == Some('`')
  let first = if quoted { from + 1 } else { from }
  guard line.get(first) is Some(c) && (ascii_letter(c) || c == '_') else {
    return None
  }
  let end = @lexer.take_while(line, first + 1, c => {
    @lexer.ascii_word(c) || c == '$'
  })
  if !quoted {
    Some(end)
  } else if line.get(end) == Some('`') {
    Some(end + 1)
  } else {
    None
  }
}

///|
fn number_length(tail : StringView) -> Int32? {
  lexmatch tail with longest {
    (
      re"^-?(?:0b[01][01_]*|0o[0-7][0-7_]*|0x[0-9A-Fa-f][0-9A-Fa-f_]*(?:(?:\.[0-9A-Fa-f][0-9A-Fa-f_]*)?[Pp]-?[0-9][0-9_]*)?|[0-9][0-9_]*(?:\.[0-9][0-9_]*)?(?:[Ee]-?[0-9][0-9_]*)?)" as num,
      after=_,
    ) => Some(num.length())
    _ => None
  }
}

///|
fn State::base(self : State, s : Cursor, previous : String?) -> String? {
  let line = s.line
  let raw = line.get(s.pos)
  if raw is Some(c) && @tokenizer.is_space(c) {
    s.pos = @tokenizer.whitespace_end(line, s.pos)
    return None
  }
  if raw == Some('/') {
    if s.match_text("//") {
      s.pos = line.length()
      return Some("comment")
    }
    if s.match_text("/*") {
      self.stack.push(Comment)
      return self.comment(s)
    }
  }
  let i = index_at(line, s.pos)
  let unit = line.get(i)
  match unit {
    Some('#') if line.get(i + 1) is Some(c) && ascii_letter(c) => {
      s.pos += @lexer.take_while(line, i + 2, ascii_letter) - i
      return Some("builtin")
    }
    Some('@' | '.' as prefix) if identifier_end(line, i + 1) is Some(end) => {
      s.pos += end - i
      return if prefix == '@' { Some("attribute") } else { Some("property") }
    }
    Some('0'..<='9' | '-') if number_length(line[i:]) is Some(n) => {
      s.pos += n
      return Some("number")
    }
    _ => ()
  }
  if raw is Some(c) && operators.contains_code_unit(c) {
    s.advance()
    return Some("operator")
  }
  if raw is Some(c) && punc.contains_code_unit(c) {
    s.advance()
    ignore(s.match_text(".."))
    return Some("punctuation")
  }
  if unit is Some('"' | '\'' as q) {
    let triple = q == '"' &&
      line.get(i + 1) == Some('"') &&
      line.get(i + 2) == Some('"')
    s.pos += if triple { 3 } else { 1 }
    self.stack.push(Str(q, triple))
    return self.string(s, q, triple)
  }
  if identifier_end(line, i) is Some(end) {
    s.pos += end - i
    let from = index_at(line, s.start)
    let limit = index_at(line, s.pos)
    if limit > from &&
      limit - from <= longest_word &&
      !line[from].is_trailing_surrogate() &&
      !line[limit - 1].is_leading_surrogate() {
      if vocabulary.get(line[from:limit].to_owned()) is Some(style) {
        if style == "define" {
          self.prev = Some("define")
          return Some("keyword")
        }
        return Some(style)
      }
    }
    return if previous == Some("define") {
      Some("def")
    } else {
      Some("variable")
    }
  }
  s.advance()
  None
}

///|
fn State::string(
  self : State,
  s : Cursor,
  q : UInt16,
  triple : Bool,
) -> String? {
  let delimiter = if triple { "\"\"\"" } else if q == '"' { "\"" } else { "'" }
  let mut escaped = false
  while s.pos < s.line.length() {
    let c = s.line.get(s.pos)
    if escaped {
      s.advance()
      if c == Some('(') {
        self.stack.push(UntilClosingParen(Ref(0)))
        return Some("string")
      }
      escaped = false
    } else if s.match_text(delimiter) {
      ignore(self.stack.pop())
      return Some("string")
    } else {
      s.advance()
      escaped = c == Some('\\')
    }
  }
  if !triple {
    ignore(self.stack.pop())
  }
  Some("string")
}

///|
fn State::comment(self : State, s : Cursor) -> String? {
  while s.pos < s.line.length() {
    let c = s.line.get(s.pos)
    s.advance()
    if c == Some('/') && s.eat('*') {
      self.stack.push(Comment)
    } else if c == Some('*') && s.eat('/') {
      ignore(self.stack.pop())
      break
    }
  }
  Some("comment")
}

///|
fn State::current(self : State, s : Cursor, previous : String?) -> String? {
  match self.stack.last() {
    None => self.base(s, previous)
    Some(Str(q, t)) => self.string(s, q, t)
    Some(Comment) => self.comment(s)
    Some(UntilClosingParen(depth)) => {
      let style = self.base(s, previous)
      if style == Some("punctuation") {
        if s.one_unit('(') {
          depth.val += 1
        } else if s.one_unit(')') {
          if depth.val == 0 {
            s.pos -= 1
            ignore(self.stack.pop())
            return self.current(s, None)
          }
          depth.val -= 1
        }
      }
      style
    }
  }
}

///|
fn State::read(self : State, s : Cursor) -> String? {
  let previous = self.prev
  self.prev = None
  let style = self.current(s, previous)
  match style {
    None | Some("comment") => self.prev = previous
    Some(k) => if self.prev is None { self.prev = Some(k) }
  }
  style
}

///|
/// Tokenize one line of Swift, retaining definition, string interpolation and
/// nested comment state. Endpoints are scalar-aligned UTF-16 offsets.
///
/// ```mbt check
/// test {
///   assert_eq(@swift.State::new().tokenize_line("let x")[2].style, Some("def"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @lexer.spans_from_code_units(line, pos => {
    let s : Cursor = { line, start: pos, pos, }
    let k = self.read(s)
    (s.pos, k)
  })
}

///|
/// Highlight a Swift document by line, preserving empty lines.
///
/// ```mbt check
/// test {
///   assert_eq(@swift.tokenize("let x\r\n")[1], [])
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let st = State::new()
  @tokenizer.lines(text).map(line => st.tokenize_line(line)).collect()
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  let cur : Cursor = { line, pos, start, }
  let style = self.read(cur)
  (cur.pos, style)
}

///|
/// Whether a string or comment continues at the next token.
pub fn State::in_literal(self : State) -> Bool {
  self.stack.last() is Some(Str(_, _) | Comment)
}

///|
/// The previous non-comment token classification.
pub fn State::previous(self : State) -> String? {
  self.prev
}

///|
/// Copy the editor's tokenizer stack. An active string interpolation keeps
/// its shared parenthesis-depth counter until the closing parenthesis.
pub fn State::copy_for_editor(self : State) -> State {
  { ..self, stack: self.stack.copy(), }
}
