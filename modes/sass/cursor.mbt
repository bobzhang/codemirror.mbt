///|
priv struct Cursor {
  line : String
  start : Int32
  mut pos : Int32
  line_start : Int32
  trailing_start : Int32?
  indentation : () -> Int32
  lower : (String, Int32, Int32) -> String
}

///|
fn index_at(line : String, i : Int32) -> Int32 {
  if i < 0 {
    (line.length() + i).max(0)
  } else {
    i.min(line.length())
  }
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
fn trailing_space_start(line : String) -> Int32 {
  for i = line.length(); i > 0; i = i - 1 {
    if !@tokenizer.is_space(line[i - 1]) {
      break i
    }
  } nobreak {
    0
  }
}

///|
fn Cursor::at_line_end(s : Cursor) -> Bool {
  if s.pos >= s.line.length() {
    return true
  }
  let start = index_at(s.line, s.pos)
  if s.trailing_start is Some(a) {
    return start >= a && start < s.line.length()
  }
  // Embedded editor buffers can change between callbacks. Inspect both ends
  // so either a nearby value or a short trailing gap rejects immediately.
  for lo = start, hi = s.line.length() - 1; lo <= hi; lo = lo + 1, hi = hi - 1 {
    if !@tokenizer.is_space(s.line[lo]) || !@tokenizer.is_space(s.line[hi]) {
      return false
    }
  }
  start < s.line.length()
}

///|
fn Cursor::sol(s : Cursor) -> Bool {
  s.pos == s.line_start
}

///|
fn at(line : String, i : Int32, text : String) -> Bool {
  i >= 0 &&
  text.length() <= line.length() - i &&
  line.unsafe_range_equal(start=i, text, other_start=0, len=text.length())
}

///|
fn Cursor::match_str(s : Cursor, text : String) -> Bool {
  let a = index_at(s.line, s.pos)
  if index_at(s.line, s.pos + text.length()) - a == text.length() &&
    at(s.line, a, text) {
    s.pos += text.length()
    true
  } else {
    false
  }
}

///|
fn Cursor::current_is(s : Cursor, text : String) -> Bool {
  let a = index_at(s.line, s.start)
  index_at(s.line, s.pos) - a == text.length() && at(s.line, a, text)
}

///|
fn Cursor::word(s : Cursor) -> String {
  (s.lower)(s.line, s.start, s.pos)
}

///|
fn word(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '-'
}

///|
fn Cursor::eat_word(s : Cursor) -> Bool {
  let old = s.pos
  if old >= 0 && old < s.line.length() {
    s.pos = @lexer.take_while(s.line, old, word)
  }
  s.pos > old
}

///|
fn Cursor::eat_space(s : Cursor) -> Unit {
  if s.pos >= 0 && s.pos < s.line.length() {
    s.pos = @tokenizer.whitespace_end(s.line, s.pos)
  }
}

///|
fn Cursor::skip_to(s : Cursor, text : String) -> Bool {
  let a = s.pos.clamp(min=0, max=s.line.length())
  let tail = s.line[a:]
  if tail.find(text) is Some(n) {
    s.pos = tail.start_offset() + n
    true
  } else {
    false
  }
}

///|
priv enum Pattern {
  Vendor
  Name
  Number
  UnitName
  Keyword
  UrlWord
  MixinDef
  MixinUse
  ExtendArg
  Directive
  PropertyValue
  Colon
  Comma
  Pseudo
  Hex
  Operator
  BangWord
}

///|
fn Pattern::end(p : Pattern, line : String, i : Int32) -> Int32 {
  let c = line.get(i)
  match p {
    Vendor => {
      if c != Some('-') {
        return i
      }
      let j = @lexer.take_while(line, i + 1, @lexer.ascii_word)
      if j > i + 1 && line.get(j) == Some('-') {
        j + 1
      } else {
        i
      }
    }
    Name => @lexer.take_while(line, i, word)
    Number => {
      let start = if c == Some('-') { i + 1 } else { i }
      let j = @lexer.take_while(line, start, c => c is ('0'..<='9' | '.'))
      if j > start {
        j
      } else {
        i
      }
    }
    UnitName =>
      if (at(line, i, "px") || at(line, i, "em") || at(line, i, "in")) &&
        !(line.get(i + 2) is Some(n) && @lexer.ascii_word(n)) {
        i + 2
      } else {
        i
      }
    Keyword =>
      if at(line, i, "true") || at(line, i, "null") || at(line, i, "auto") {
        i + 4
      } else if at(line, i, "false") {
        i + 5
      } else {
        i
      }
    UrlWord => if at(line, i, "url") { i + 3 } else { i }
    MixinDef | MixinUse => {
      let first : UInt16 = if p is MixinDef { '=' } else { '+' }
      if c == Some(first) && line.get(i + 1) is Some(n) && word(n) {
        @lexer.take_while(line, i + 2, word)
      } else {
        i
      }
    }
    ExtendArg => {
      let j = @tokenizer.whitespace_end(line, i)
      if line.get(j) is Some(n) && @lexer.ascii_word(n) {
        j + 1
      } else {
        i
      }
    }
    Directive => {
      if c != Some('@') {
        return i
      }
      for name in directives {
        if at(line, i + 1, name) {
          return i + 1 + name.length()
        }
      }
      i
    }
    PropertyValue | Colon | Comma => {
      let j = @lexer.take_while(line, i, c => c == ' ')
      if p is Comma {
        return if line.get(j) == Some(',') { j + 1 } else { i }
      }
      if line.get(j) != Some(':') {
        return i
      }
      if p is Colon {
        return j + 1
      }
      let k = @lexer.take_while(line, j + 1, c => c == ' ')
      if line.get(k) is Some(n) &&
        (word(n) || n is ('+' | '$' | '#' | '!' | '(' | '"' | '\'')) {
        k + 1
      } else {
        i
      }
    }
    Pseudo => {
      if c != Some(':') {
        return i
      }
      let start = if line.get(i + 1) == Some(':') { i + 2 } else { i + 1 }
      if line.get(start) is Some('A'..<='Z' | 'a'..<='z' | '_') {
        @lexer.take_while(line, start + 1, word)
      } else {
        i
      }
    }
    Hex => {
      let mut n = 0
      while n < 6 &&
            line.get(i + n) is Some('0'..<='9' | 'a'..<='f' | 'A'..<='F') {
        n += 1
      }
      if n == 6 {
        i + 6
      } else if n >= 3 {
        i + 3
      } else {
        i
      }
    }
    Operator =>
      match c {
        Some(
          '('
          | ')'
          | '='
          | '>'
          | '<'
          | '+'
          | '-'
          | '/'
          | '*'
          | '%'
          | ';'
          | '{'
          | '}'
          | ':',
        ) => i + 1
        Some('!') if line.get(i + 1) == Some('=') => i + 2
        _ =>
          if at(line, i, "and") || at(line, i, "not") {
            i + 3
          } else if at(line, i, "or") {
            i + 2
          } else {
            i
          }
      }
    BangWord => @lexer.take_while(line, i, @lexer.ascii_word)
  }
}

///|
let directives : Array[String] = [
  "else if", "if", "media", "else", "for", "each", "while", "mixin", "function",
]

///|
fn Cursor::matches(s : Cursor, p : Pattern, consume~ : Bool = true) -> Bool {
  let a = index_at(s.line, s.pos)
  let b = p.end(s.line, a)
  if b <= a {
    false
  } else {
    if consume {
      s.pos += b - a
    }
    true
  }
}
