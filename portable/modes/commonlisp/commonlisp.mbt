///|
priv enum IndentTo {
  Pending
  Next
  At(Int32)
}

///|
// CodeMirror's copies share the active indentation contexts.
priv struct Context {
  prev : Context?
  start : Int32
  mut indent : IndentTo
}

///|
priv enum Phase {
  Base
  Quoted
  Comment
}

///|
priv enum Kind {
  Other
  Space
  Open
  Close
  Symbol
}

///|
struct State {
  indent_unit : Int32
  mut phase : Phase
  mut ctx : Context
  mut last : Kind
}

///|
/// Start a Common Lisp document with the editor's default indentation unit.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  {
    indent_unit,
    phase: Base,
    ctx: { prev: None, start: 0, indent: At(0), },
    last: Other,
  }
}

///|
priv struct Cursor {
  line : String
  start : Int32
  mut pos : Int32
  origin : Int32
  column : () -> Int32
}

///|
fn slice_index(line : String, i : Int32) -> Int32 {
  if i < 0 {
    (line.length() + i).max(0)
  } else {
    i.min(line.length())
  }
}

///|
fn Cursor::current(s : Cursor) -> StringView {
  let a = slice_index(s.line, s.start)
  let end = slice_index(s.line, s.pos).max(a)
  s.line.unsafe_view(start=a, end~)
}

///|
fn Cursor::next(s : Cursor) -> UInt16? {
  let c = s.line.get(s.pos)
  if s.pos < s.line.length() {
    s.pos += 1
  }
  c
}

///|
fn symbol(c : UInt16) -> Bool {
  !@tokenizer.is_space(c) &&
  !(c is ('\'' | '`' | ',' | '@' | '(' | ')' | '[' | ']' | '"' | ';'))
}

///|
fn read_symbol(s : Cursor) -> Unit {
  while s.pos < s.line.length() {
    let c = s.next()
    if c == Some('\\') {
      ignore(s.next())
    } else if !(c is Some(n) && symbol(n)) {
      s.pos -= 1
      break
    }
  }
}

///|
fn body(word : StringView) -> Bool {
  word.has_prefix("with") ||
  word.has_prefix("def") ||
  word.has_prefix("do") ||
  word.has_prefix("prog") ||
  word.has_suffix("case") ||
  word == "cond" ||
  word.has_suffix("bind") ||
  word.has_suffix("when") ||
  word.has_suffix("unless")
}

///|
fn special(word : StringView) -> Bool {
  match word {
    "block"
    | "return-from"
    | "catch"
    | "load-time-value"
    | "setq"
    | "eval-when"
    | "locally"
    | "symbol-macrolet"
    | "flet"
    | "macrolet"
    | "tagbody"
    | "function"
    | "multiple-value-call"
    | "the"
    | "go"
    | "multiple-value-prog1"
    | "throw"
    | "if"
    | "progn"
    | "unwind-protect"
    | "labels"
    | "progv"
    | "quote" => true
    _ => {
      // The pinned expression spells this alternative as "let*".
      if !word.has_prefix("le") {
        return false
      }
      for i in 2..<word.length() {
        if word[i] != 't' {
          return false
        }
      }
      true
    }
  }
}

///|
fn sign_end(line : String, i : Int32) -> Int32 {
  if line.get(i) is Some('+' | '-') {
    i + 1
  } else {
    i
  }
}

///|
fn digits(line : String, i : Int32) -> Int32 {
  @lexer.take_while(line, i, c => c is ('0'..<='9'))
}

///|
fn number_end(line : String, i : Int32) -> Int32 {
  if line.get(i) == Some('#') {
    let radix = line.get(i + 1)
    if !(radix is Some('b' | 'o' | 'x')) {
      return i
    }
    let start = sign_end(line, i + 2)
    let end = @lexer.take_while(line, start, c => {
      match radix {
        Some('b') => c is ('0'..<='1')
        Some('o') => c is ('0'..<='7')
        _ => c is ('0'..<='9' | 'a'..<='f')
      }
    })
    return if end > start { end } else { i }
  }
  let start = sign_end(line, i)
  let end = if line.get(start) == Some('.') {
    let k = digits(line, start + 1)
    if k == start + 1 {
      return i
    }
    k
  } else {
    let k = digits(line, start)
    if k == start {
      return i
    }
    k
  }
  if line.get(end) is Some('e' | 'f' | 'd') {
    let p = sign_end(line, end + 1)
    let k = digits(line, p)
    if k > p {
      return k
    }
  }
  end
}

///|
fn State::quoted(self : State, s : Cursor) -> (String?, Kind) {
  let mut escaped = false
  while s.pos < s.line.length() {
    let c = s.next()
    if c == Some('"') && !escaped {
      self.phase = Base
      break
    }
    escaped = !escaped && c == Some('\\')
  }
  (Some("string"), Other)
}

///|
fn State::comment(self : State, s : Cursor) -> (String?, Kind) {
  let mut bar = false
  while s.pos < s.line.length() {
    let c = s.next()
    if bar && c == Some('#') {
      self.phase = Base
      break
    }
    bar = c == Some('|')
  }
  (Some("comment"), Space)
}

///|
fn State::base(self : State, s : Cursor) -> (String?, Kind) {
  if s.line.get(s.pos) is Some(c) && @tokenizer.is_space(c) {
    s.pos = @tokenizer.whitespace_end(s.line, s.pos)
    return (None, Space)
  }
  let i = slice_index(s.line, s.pos)
  let end = number_end(s.line, i)
  if end > i {
    s.pos += end - i
    return (Some("number"), Other)
  }
  let ch = s.next()
  let ch = if ch == Some('\\') { s.next() } else { ch }
  match ch {
    Some('"') => {
      self.phase = Quoted
      self.quoted(s)
    }
    Some('(') => (Some("bracket"), Open)
    Some(')' | ']') => (Some("bracket"), Close)
    Some(';') => {
      s.pos = s.line.length()
      (Some("comment"), Space)
    }
    Some('\'' | '`' | ',' | '@') => (None, Other)
    Some('|') => {
      let a = s.pos.clamp(min=0, max=s.line.length())
      if s.line.unsafe_view(start=a, end=s.line.length()).find_code_unit('|')
        is Some(n) {
        s.pos = a + n + 1
        (Some("symbol"), Other)
      } else {
        s.pos = s.line.length()
        (Some("error"), Other)
      }
    }
    Some('#') =>
      match s.next() {
        Some('(') => (Some("bracket"), Open)
        Some('+' | '-' | '=' | '.' | '\'') => (None, Other)
        Some('0'..<='9') => {
          let a = slice_index(s.line, s.pos)
          let end = digits(s.line, a)
          if s.line.get(end) == Some('#') {
            s.pos += end + 1 - a
            (None, Other)
          } else {
            (Some("error"), Other)
          }
        }
        Some('|') => {
          self.phase = Comment
          self.comment(s)
        }
        Some(':') => {
          read_symbol(s)
          (Some("meta"), Other)
        }
        Some('\\') => {
          ignore(s.next())
          read_symbol(s)
          (Some("string-2"), Other)
        }
        _ => (Some("error"), Other)
      }
    _ => {
      read_symbol(s)
      let word = s.current()
      if word == "." {
        return (None, Other)
      }
      let k = if word == "nil" || word == "t" || word.has_prefix(":") {
        "atom"
      } else if self.last is Open && (body(word) || special(word)) {
        "keyword"
      } else if word.has_prefix("&") {
        "variable-2"
      } else {
        "variable"
      }
      (Some(k), Symbol)
    }
  }
}

///|
fn State::read(self : State, s : Cursor) -> String? {
  if s.pos == s.origin && !(self.ctx.indent is At(_)) {
    self.ctx.indent = At(self.ctx.start + 1)
  }
  let (style, kind) = match self.phase {
    Base => self.base(s)
    Quoted => self.quoted(s)
    Comment => self.comment(s)
  }
  if !(kind is Space) {
    match self.ctx.indent {
      Pending =>
        self.ctx.indent = if kind is Symbol && body(s.current()) {
          At(self.ctx.start + self.indent_unit)
        } else {
          Next
        }
      Next => self.ctx.indent = At((s.column)())
      At(_) => ()
    }
    self.last = kind
  }
  if kind is Open {
    self.ctx = { prev: Some(self.ctx), start: (s.column)(), indent: Pending, }
  } else if kind is Close {
    self.ctx = self.ctx.prev.unwrap_or(self.ctx)
  }
  style
}

///|
/// Return the indentation that the editor would suggest for the next line.
pub fn State::indent(self : State) -> Int32 {
  match self.ctx.indent {
    At(n) => n
    _ => self.ctx.start + 1
  }
}

///|
/// Highlight one line and retain Common Lisp string, comment and list state.
/// The returned half-open UTF-16 spans enclose whole Unicode scalars.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @commonlisp.State::new().tokenize_line("(if x)")[1].style,
///     Some("keyword"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let text = @tokenizer.Line::new(line, tab_size~)
  @lexer.spans_from_code_units(line, pos => {
    let s : Cursor = {
      line,
      start: pos,
      pos,
      origin: 0,
      column: () => text.column(pos),
    }
    let k = self.read(s)
    (s.pos, k)
  })
}

///|
/// Highlight a document, preserving empty and trailing lines.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let st = State::new()
  @tokenizer.lines(text)
  .map(line => st.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Copy the editor's lexical state. Both states share the indentation of
/// open lists, including the column established by a later token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one UTF-16 token using the editor's token start, hidden origin, and column.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start~ : Int32,
  origin~ : Int32,
  column~ : () -> Int32,
) -> (Int32, String?) {
  let cursor : Cursor = { line, pos, start, origin, column, }
  let style = self.read(cursor)
  (cursor.pos, style)
}
