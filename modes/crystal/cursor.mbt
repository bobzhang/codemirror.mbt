///|
priv struct Cursor {
  line : String
  start : Int32
  mut pos : Int32
  line_start : Int32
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
fn Cursor::eat(s : Cursor, unit : UInt16) -> Bool {
  if s.line.get(s.pos) == Some(unit) {
    s.pos += 1
    true
  } else {
    false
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
fn Cursor::space(s : Cursor) -> Bool {
  if s.line.get(s.pos) is Some(c) && @tokenizer.is_space(c) {
    s.pos = @tokenizer.whitespace_end(s.line, s.pos)
    true
  } else {
    false
  }
}

///|
fn Cursor::lit(s : Cursor, text : String, consume~ : Bool = true) -> Bool {
  let a = index_at(s.line, s.pos)
  let n = text.length()
  if index_at(s.line, s.pos + n) - a == n &&
    s.line.unsafe_range_equal(start=a, text, other_start=0, len=n) {
    if consume {
      s.pos += n
    }
    true
  } else {
    false
  }
}

///|
fn Cursor::current_is(s : Cursor, text : String) -> Bool {
  let a = index_at(s.line, s.start)
  let b = index_at(s.line, s.pos)
  b - a == text.length() &&
  s.line.unsafe_range_equal(start=a, text, other_start=0, len=b - a)
}

///|
fn Cursor::word(s : Cursor) -> StringView {
  // Upstream tests keywords at the initial ASCII word boundary of current().
  let a = index_at(s.line, s.start)
  let b = index_at(s.line, s.pos)
  for i = a; i < b; i = i + 1 {
    if !@lexer.ascii_word(s.line[i]) {
      return if a == i { "" } else { s.line[a:i] }
    }
  }
  if b <= a {
    ""
  } else {
    s.line[a:b]
  }
}

///|
fn id_unit(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c >= 0x9f
}

///|
fn Cursor::ident(s : Cursor, upper~ : Bool = false) -> Bool {
  let i = index_at(s.line, s.pos)
  guard s.line.get(i) is Some(c) &&
    (
      c == '_' ||
      c >= 0x9f ||
      (if upper { c is ('A'..<='Z') } else { c is ('a'..<='z') })
    ) else {
    return false
  }
  s.pos += @lexer.take_while(s.line, i + 1, id_unit) - i
  true
}

///|
priv enum Operator {
  Arithmetic
  Conditional
  Indexing
  Other
}

///|
fn Cursor::punct(s : Cursor, family : Operator) -> Bool {
  let i = index_at(s.line, s.pos)
  let c = s.line.get(i)
  let d = s.line.get(i + 1)
  let n = match family {
    Arithmetic =>
      match c {
        Some('-' | '+' | '/' | '%' | '|' | '&' | '^') => 1
        Some('*') => if d == Some('*') { 2 } else { 1 }
        Some('<' | '>') if d is Some('<' | '>') => 2
        _ => 0
      }
    Conditional =>
      match c {
        Some('=' | '!') if d == Some('~') => 2
        Some('=') if d == Some('=') && s.line.get(i + 2) == Some('=') => 3
        Some('<') if d == Some('=') && s.line.get(i + 2) == Some('>') => 3
        Some('<' | '>' | '=' | '!') => if d == Some('=') { 2 } else { 1 }
        Some('|' | '&') if d is Some('|' | '&') => 2
        Some('~') => 1
        _ => 0
      }
    Indexing =>
      if c == Some('[') && d == Some(']') {
        if s.line.get(i + 2) is Some('?' | '=') {
          3
        } else {
          2
        }
      } else {
        0
      }
    Other =>
      match c {
        Some('.') =>
          if d == Some('.') && s.line.get(i + 2) == Some('.') {
            3
          } else {
            1
          }
        Some('-') if d == Some('>') => 2
        Some('?' | ':') => 1
        _ => 0
      }
  }
  s.pos += n
  n > 0
}

///|
fn Cursor::qmark(s : Cursor) -> Unit {
  if s.line.get(s.pos) is Some('?' | '!') {
    s.pos += 1
  }
}

///|
fn Cursor::here(s : Cursor) -> (String, Bool)? {
  let i = index_at(s.line, s.pos)
  guard s.line.get(i) == Some('<') &&
    s.line.get(i + 1) == Some('<') &&
    s.line.get(i + 2) == Some('-') else {
    return None
  }
  let quoted = s.line.get(i + 3) == Some('\'')
  let start = i + (if quoted { 4 } else { 3 })
  guard s.line.get(start) is Some('A'..<='Z') else { return None }
  let end = @lexer.take_while(s.line, start + 1, @lexer.ascii_word)
  guard !quoted || s.line.get(end) == Some('\'') else { return None }
  s.pos += end - i + (if quoted { 1 } else { 0 })
  Some((s.line[start:end].to_owned(), !quoted))
}

///|
fn Cursor::digits(s : Cursor, base : UInt16) -> Unit {
  let i = index_at(s.line, s.pos)
  s.pos += @lexer.take_while(s.line, i, c => {
      c == '_' ||
      (match base {
        'x' => c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
        'o' => c is ('0'..<='7')
        _ => c is ('0' | '1')
      })
    }) -
    i
}

///|
fn Cursor::number(s : Cursor) -> Unit {
  let i = index_at(s.line, s.pos)
  let mut j = @lexer.take_while(s.line, i, c => c is ('0'..<='9' | '_'))
  if s.line.get(j) == Some('.') && s.line.get(j + 1) is Some('0'..<='9' | '_') {
    j = @lexer.take_while(s.line, j + 1, c => c is ('0'..<='9' | '_'))
  }
  if s.line.get(j) is Some('e' | 'E') {
    let start = j + (if s.line.get(j + 1) is Some('+' | '-') { 2 } else { 1 })
    if s.line.get(start) is Some('0'..<='9') {
      j = @lexer.take_while(s.line, start, c => c is ('0'..<='9'))
    }
  }
  s.pos += j - i
}
