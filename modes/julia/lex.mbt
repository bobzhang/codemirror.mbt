///|
priv struct Cursor {
  line : String
  mut pos : Int32
  start : Int32
  line_start : Int32
  lookahead : Ref[Lookahead?]?
  width : (UInt16) -> Int32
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
fn Cursor::offset(self : Cursor) -> Int32 {
  slice_index(self.line, self.pos)
}

///|
fn Cursor::consume(self : Cursor, end : Int32) -> Unit {
  self.pos += end - self.offset()
}

///|
fn Cursor::current(self : Cursor) -> String {
  let from = slice_index(self.line, self.start)
  self.line.unsafe_view(start=from, end=self.offset().max(from)).to_owned()
}

///|
fn Cursor::next(self : Cursor) -> Unit {
  match self.line.get(self.pos) {
    Some(c) => self.pos += (self.width)(c)
    None if self.pos < self.line.length() => self.pos += 1
    _ => ()
  }
}

///|
fn prefix(line : String, at : Int32, s : String) -> Bool {
  at >= 0 &&
  s.length() <= line.length() - at &&
  line.unsafe_view(start=at, end=at + s.length()) == s[:]
}

///|
fn Cursor::literal(self : Cursor, s : String, consume~ : Bool = true) -> Bool {
  let start = self.offset()
  if prefix(self.line, start, s) {
    if consume {
      self.pos += s.length()
    }
    true
  } else {
    false
  }
}

///|
fn word(line : String, at : Int32) -> String {
  let end = @lexer.take_while(line, at, @lexer.ascii_word)
  if end == at {
    ""
  } else {
    line[at:end].to_owned()
  }
}

///|
fn named(line : String, at : Int32, literal : String) -> Bool {
  prefix(line, at, literal) &&
  !(line.get(at + literal.length()) is Some(c) && @lexer.ascii_word(c))
}

///|
fn identifier_start(c : UInt16) -> Bool {
  c == '_' || c >= 0x00A1 || c is ('a'..<='z' | 'A'..<='Z')
}

///|
fn identifier_end(
  line : String,
  at : Int32,
  exclude_composition~ : Bool = false,
) -> Int32? {
  guard line.get(at) is Some(c) &&
    identifier_start(c) &&
    !(exclude_composition && c == 0x2218) else {
    return None
  }
  let end = @lexer.take_while(line, at + 1, c => {
    (@lexer.ascii_word(c) || c >= 0x00A1) &&
    !(exclude_composition && c == 0x2218)
  })
  Some(@lexer.take_while(line, end, c => c == '!'))
}

///|
let prefixed_operators : Array[String] = [
  "<:", ">:", "<=", ">=", "==", "<<=", "<<", ">>>=", ">>>", ">>=", ">>", "=>", "-->",
  "->", "<---", "<-->", "<--", "//",
]

///|
fn operator_end(line : String, at : Int32, prefixed~ : Bool) -> Int32? {
  guard line.get(at) is Some(c) else { return None }
  if !prefixed && prefix(line, at, "!==") {
    return Some(at + 3)
  }
  if c is ('<' | '>' | '=' | '-' | '/') {
    for op in prefixed_operators {
      if prefix(line, at, op) {
        return Some(at + op.length())
      }
    }
  }
  if prefixed && c == '.' && line.get(at + 1) == Some('.') {
    return Some(if line.get(at + 2) == Some('.') { at + 3 } else { at + 2 })
  }
  if c
    is ('\\' | '%' | '*' | '+' | '-' | '<' | '>' | '!' | '/' | '^' | '|' | '&') ||
    (if prefixed { c == '.' } else { c is ('÷' | '⊻') }) {
    return Some(if line.get(at + 1) == Some('=') { at + 2 } else { at + 1 })
  }
  if c is ('?' | '$' | '~' | ':') {
    return Some(at + 1)
  }
  if !prefixed {
    if c
      is ('='
      | '×'
      | '∈'
      | '∉'
      | '∋'
      | '∌'
      | '∘'
      | '√'
      | '∛'
      | '∩'
      | '∪'
      | '≠'
      | '≤'
      | '≥'
      | '⊆'
      | '⊈'
      | '⊊'
      | '⋅') {
      return Some(at + 1)
    }
    if c == 'i' {
      let n = if named(line, at, "in") {
        2
      } else if named(line, at, "isa") {
        3
      } else {
        return None
      }
      let after = at + n
      if line.get(after) != Some('(') &&
        !(line.get(after) is Some(ch) &&
        !line_break(ch) &&
        line.get(after + 1) == Some('(')) {
        return Some(after)
      }
    }
  }
  None
}

///|
fn line_break(c : UInt16) -> Bool {
  c is ('\r' | '\n' | '\u2028' | '\u2029')
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn hex(c : UInt16) -> Bool {
  digit(c) || c is ('a'..<='f' | 'A'..<='F')
}

///|
fn digits(line : String, start : Int32) -> Int32 {
  if line.get(start) is Some(c) && digit(c) {
    @lexer.take_while(line, start + 1, c => digit(c) || c == '_')
  } else {
    start
  }
}

///|
fn exp_end(line : String, at : Int32, underscores~ : Bool) -> Int32 {
  let from = if line.get(at + 1) is Some('+' | '-') { at + 2 } else { at + 1 }
  let end = @lexer.take_while(line, from, c => {
    digit(c) || (underscores && c == '_')
  })
  if end > from {
    end
  } else {
    at
  }
}

///|
fn Cursor::number(self : Cursor) -> Unit {
  let line = self.line
  let pos = self.offset()
  if line.get(pos) == Some('0') &&
    line.get(pos + 1) is Some('x' | 'X') &&
    line.get(pos + 2) == Some('.') {
    let e = @lexer.take_while(line, pos + 3, c => hex(c) || c == '_')
    if e > pos + 3 && line.get(e) is Some('p' | 'P') {
      let end = exp_end(line, e, underscores=true)
      if end > e {
        self.consume(end)
      }
    }
  }
  // The pinned rules run successively rather than choosing a single radix.
  for prefix in ['x', 'b', 'o'] {
    let pos = self.offset()
    if line.get(pos) == Some('0') &&
      line.get(pos + 1) is Some(c) &&
      (c.to_int() | 32) == prefix.to_int() {
      let e = @lexer.take_while(line, pos + 2, c => {
        c == '_' ||
        (match prefix {
          'x' => hex(c)
          'b' => c is ('0' | '1')
          _ => c is ('0'..<='7')
        })
      })
      if e > pos + 2 {
        self.consume(e)
      }
    }
  }
  let mut pos = self.offset()
  let integer = digits(line, pos)
  if line.get(integer) == Some('.') && line.get(integer + 1) != Some('.') {
    pos = digits(line, integer + 1)
  }
  if line.get(pos) is Some('e' | 'E' | 'f' | 'F') {
    pos = exp_end(line, pos, underscores=true)
  }
  self.consume(pos)
  let mut pos = self.offset()
  let e = digits(line, pos)
  if e > pos {
    pos = e
    if line.get(pos) is Some('e' | 'E') {
      pos = exp_end(line, pos, underscores=false)
    }
  }
  self.consume(pos)
  let suffix = self.offset()
  if named(line, suffix, "im") {
    self.consume(suffix + 2)
  }
}

///|
fn char_end(line : String, at : Int32) -> Int32? {
  guard line.get(at) is Some(c) else { return None }
  let end = if c == '\\' {
    guard line.get(at + 1) is Some(escape) else { return None }
    if escape == 'x' || escape is ('0'..<='7') {
      let from = if escape == 'x' { at + 2 } else { at + 1 }
      let width = if escape == 'x' { 2 } else { 3 }
      let mut end = from
      while end - from < width &&
            line.get(end) is Some(v) &&
            (if escape == 'x' { hex(v) } else { v is ('0'..<='7') }) {
        end += 1
      }
      guard end > from else { return None }
      end
    } else if escape
      is ('a'
      | 'b'
      | 'e'
      | 'f'
      | 'n'
      | 'r'
      | 't'
      | 'v'
      | '0'
      | '%'
      | '?'
      | '\''
      | '"'
      | '\\') {
      at + 2
    } else {
      return None
    }
  } else if (c.is_leading_surrogate() || c.is_trailing_surrogate()) &&
    line.get(at + 1) is Some(v) &&
    v.is_trailing_surrogate() {
    at + 2
  } else if c != '\'' && !c.is_leading_surrogate() && !c.is_trailing_surrogate() {
    at + 1
  } else {
    return None
  }
  if line.get(end) == Some('\'') {
    Some(end + 1)
  } else {
    None
  }
}

///|
fn unicode_escape(line : String, at : Int32) -> (Int32, Bool)? {
  guard line.get(at) == Some('\\') &&
    line.get(at + 1) is Some('u' | 'U' as prefix) else {
    return None
  }
  let from = at + 2
  let mut end = from
  let mut value = 0U
  while end - from < 8 && line.get(end) is Some(c) && hex(c) {
    let n = c.to_uint() & 31
    value = value * 16 + (if digit(c) { c.to_uint() - 48 } else { n + 9 })
    end += 1
  }
  guard line.get(end) == Some('\'') else { return None }
  let size = end - from
  if size > 0 && size <= 4 {
    Some((end, value < 0xD800 || value > 0xDFFF))
  } else if prefix == 'U' && size >= 5 {
    Some((end, value <= 0x10FFFF))
  } else {
    None
  }
}

///|
fn prefixed_end(line : String, start : Int32) -> Int32? {
  match identifier_end(line, start) {
    Some(end) => Some(end)
    None => operator_end(line, start, prefixed=true)
  }
}

///|
#derive(Eq)
priv enum LookaheadKind {
  StringPrefix
  Parameter
}

///|
priv struct Lookahead {
  from : Int32
  end : Int32
  kind : LookaheadKind
}

///|
/// A composition operator or an incomplete parameter list may return short
/// tokens inside the same lookahead. Reuse the end of the examined range.
fn Cursor::scan_ahead(
  self : Cursor,
  start : Int32,
  kind : LookaheadKind,
) -> Int32 {
  let line = self.line
  if self.lookahead is Some(memo) &&
    memo.val is Some(hit) &&
    hit.kind == kind &&
    start >= hit.from &&
    start < hit.end {
    return hit.end
  }
  let end = match kind {
    StringPrefix => @lexer.take_while(line, start, identifier_start)
    Parameter =>
      @lexer.take_while(line, start, c => !(c is ('{' | '}')) && !line_break(c))
  }
  if self.lookahead is Some(memo) && end - start > 1 {
    memo.val = Some({ from: start, end, kind, })
  }
  end
}
