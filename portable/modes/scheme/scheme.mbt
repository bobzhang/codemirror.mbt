///|
let keywords : Set[String] = Set::from_array(
  keywords_str.split(" ").map(s => s.to_owned()).collect(),
)

///|
let indent_keys : Set[String] = Set::from_array(
  indent_keys_str.split(" ").map(s => s.to_owned()).collect(),
)

///|
priv struct Stack {
  indent : Int32
  type_ : UInt16
  prev : Stack?
}

///|
priv enum Mode {
  Default
  Str
  Symbol
  Comment
  SExprComment
}

///|
struct State {
  mut indent_stack : Stack?
  mut indentation : Int32
  mut mode : Mode
  mut s_expr_comment : Int32?
  mut s_expr_quote : Int32?
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn symbol_char(c : UInt16) -> Bool {
  !@tokenizer.is_space(c) && !(c is ('(' | ')' | '[' | ']'))
}

///|
fn word_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) ||
  c
  is ('-'
  | '!'
  | '$'
  | '%'
  | '&'
  | '*'
  | '+'
  | '.'
  | '/'
  | ':'
  | '<'
  | '='
  | '>'
  | '?'
  | '@'
  | '^'
  | '~')
}

///|
fn current(line : String, start : Int32, end : Int32) -> StringView {
  let from = slice_index(line, start)
  line.unsafe_view(start=from, end=slice_index(line, end).max(from))
}

///|
fn State::prefixed(
  self : State,
  line : String,
  pos : Int32,
) -> (Int32, String?) {
  let mut at = pos + 1
  match line.get(at) {
    Some('|') => {
      self.mode = Comment
      return (at + 1, Some("comment"))
    }
    Some('t' | 'f' | 'T' | 'F') => return (at + 1, Some("atom"))
    Some(';') => {
      self.mode = SExprComment
      return (at + 1, Some("comment"))
    }
    _ => ()
  }
  let exact = line.get(at) is Some('e' | 'i' | 'E' | 'I')
  if exact {
    at += 1
  } else {
    at -= 1
  }
  let mut radix = 10
  if line.get(at) == Some('#') &&
    line.get(at + 1) is Some('b' | 'B' | 'o' | 'O' | 'x' | 'X' | 'd' | 'D' as c) {
    radix = match c {
      'b' | 'B' => 2
      'o' | 'O' => 8
      'x' | 'X' => 16
      _ => 10
    }
    at += 2
    if !exact &&
      line.get(at) == Some('#') &&
      line.get(at + 1) is Some('e' | 'i' | 'E' | 'I') {
      at += 2
    }
  } else if !(line.get(at) is Some('+' | '-' | '0'..<='9' | '.')) {
    return (if !exact && line.get(at) == Some('#') { at + 1 } else { at }, None)
  }
  match number_end(line, at, radix) {
    Some(end) => (end, Some("number"))
    None => (at, None)
  }
}

///|
fn State::base(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  col : () -> Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let c = line.get(pos)
  let next = match c {
    Some(c) => pos + width(c)
    None if pos < line.length() => pos + 1
    None => pos
  }
  match c {
    Some('"') => {
      self.mode = Str
      return (next, Some("string"))
    }
    Some('|') => {
      self.mode = Symbol
      return (next, Some("symbol"))
    }
    Some('\'') => {
      if line.get(next) is Some('(' | '[') {
        if self.s_expr_quote is None {
          self.s_expr_quote = Some(0)
        }
        return (next, Some("atom"))
      }
      return (@lexer.take_while(line, next, word_char), Some("atom"))
    }
    Some('#') => return self.prefixed(line, pos)
    Some(';') => return (line.length(), Some("comment"))
    Some('(' | '[' as opener) => {
      let after = @lexer.take_while(line, next, c => symbol_char(c) && c != ';')
      let indent = col()
      let key = line[next:after].to_owned()
      let (looked, delta) = if indent_keys.contains(key) {
        (after, 2)
      } else {
        let end = @tokenizer.whitespace_end(line, after)
        let len = current(line, start, end).length()
        (end, if end == line.length() || line[end] == ';' { 1 } else { len })
      }
      self.indent_stack = Some({
        indent: indent + delta,
        type_: opener,
        prev: self.indent_stack,
      })
      if self.s_expr_comment is Some(n) {
        self.s_expr_comment = Some(n + 1)
      }
      if self.s_expr_quote is Some(n) {
        self.s_expr_quote = Some(n + 1)
      }
      return (
        looked - (current(line, start, looked).length() - 1),
        Some("bracket"),
      )
    }
    Some(')' | ']' as close) => {
      let mut style = Some("bracket")
      if self.indent_stack is Some(top) &&
        top.type_ == (if close == ')' { '(' } else { '[' }) {
        self.indent_stack = top.prev
        if self.s_expr_comment is Some(n) {
          if n == 1 {
            self.s_expr_comment = None
            style = Some("comment")
          } else {
            self.s_expr_comment = Some(n - 1)
          }
        }
        if self.s_expr_quote is Some(n) {
          if n == 1 {
            self.s_expr_quote = None
            style = Some("atom")
          } else {
            self.s_expr_quote = Some(n - 1)
          }
        }
      }
      return (next, style)
    }
    _ => ()
  }
  let at = if c is Some('0'..<='9' | '+' | '-' | '.') {
    if number_end(line, pos, 10) is Some(end) {
      return (end, Some("number"))
    }
    pos
  } else {
    next
  }
  let end = if at >= 0 && at < line.length() {
    @lexer.take_while(line, at, word_char)
  } else {
    at
  }
  let word = current(line, start, end).to_owned()
  (end, Some(if keywords.contains(word) { "builtin" } else { "variable" }))
}

///|
fn State::read(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  sol : Bool,
  col : () -> Int32,
  indentation : () -> Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if self.indent_stack is None && sol {
    self.indentation = indentation()
  }
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  let (end, style) = match self.mode {
    Str | Symbol => {
      let q : UInt16 = if self.mode is Str { '"' } else { '|' }
      let name = if self.mode is Str { "string" } else { "symbol" }
      let mut end = pos.max(0)
      let mut escaped = false
      while end < line.length() {
        let c = line[end]
        end += 1
        if c == q && !escaped {
          self.mode = Default
          break
        }
        escaped = !escaped && c == '\\'
      }
      (end, Some(name))
    }
    Comment => {
      let mut end = pos.max(0)
      while end < line.length() {
        let c = line[end]
        end += 1
        if c == '|' && line.get(end) == Some('#') {
          end += 1
          self.mode = Default
          break
        }
      }
      (end, Some("comment"))
    }
    SExprComment => {
      self.mode = Default
      if ch is Some('(' | '[') {
        self.s_expr_comment = Some(0)
        self.base(line, pos, start, col, width)
      } else {
        (
          if pos >= 0 && pos < line.length() {
            @lexer.take_while(line, pos, symbol_char)
          } else {
            pos
          },
          Some("comment"),
        )
      }
    }
    Default => self.base(line, pos, start, col, width)
  }
  (
    end,
    if self.s_expr_comment is Some(_) {
      Some("comment")
    } else if self.s_expr_quote is Some(_) {
      Some("atom")
    } else {
      style
    },
  )
}

///|
/// Start a Scheme document, retaining comments, quotes and indentation across lines.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  {
    indent_stack: None,
    indentation: 0,
    mode: Default,
    s_expr_comment: None,
    s_expr_quote: None,
  }
}

///|
/// Display column for the next line.
pub fn State::indentation(self : State) -> Int32 {
  match self.indent_stack {
    None => self.indentation
    Some(stack) => stack.indent
  }
}

///|
fn columns(
  line : String,
  from : Int32,
  end : Int32,
  start : Int32,
  tab : Int32,
) -> Int32 {
  let mut col = start
  for i in from..<end {
    col += if line[i] == '\t' { tab - col % tab } else { 1 }
  }
  col
}

///|
/// Highlight one line and record its indentation and lexical state.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let tab = if tab_size == 0 { 8 } else { tab_size }
  let mut col = 0
  let indent = () => {
    columns(line, 0, @tokenizer.whitespace_end(line, 0), 0, tab)
  }
  @tokenizer.spans(line, pos => {
    let read = () => {
      self.read(
        line,
        pos,
        pos,
        pos == 0,
        () => col,
        indent,
        @tokenizer.scalar_width,
      )
    }
    let (end, style) = read()
    let (end, style) = if end == pos { read() } else { (end, style) }
    col = columns(line, pos, end, col, tab)
    (end, style)
  }).collect()
}

///|
/// Highlight a Scheme file. Returned spans are relative to each source line.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Advance one token using raw UTF-16 cursor positions.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  sol : Bool,
  col : () -> Int32,
  indentation : () -> Int32,
) -> (Int32, String?) {
  self.read(line, pos, start, sol, col, indentation, _ => 1)
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
