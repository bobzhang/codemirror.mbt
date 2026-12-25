///|
pub(all) struct Cursor {
  line : String
  mut start : Int32
  mut pos : Int32
  priv mut dotted_start : Int32
  priv mut dotted_end : Int32
  priv mut digit_start : Int32
  priv mut digit_end : Int32
}

///|
/// Start a scan of an immutable physical line. An editor callback may supply
/// signed positions and an independent token start.
#alias(new, pending_deprecated="Use `Cursor(...)` instead")
pub fn Cursor::Cursor(
  line : String,
  pos~ : Int32 = 0,
  start~ : Int32 = 0,
) -> Cursor {
  {
    line,
    pos,
    start,
    dotted_start: 0,
    dotted_end: 0,
    digit_start: 0,
    digit_end: 0,
  }
}

///|
fn index_at(line : String, offset : Int32) -> Int32 {
  if offset < 0 {
    (line.length() + offset).max(0)
  } else {
    offset.min(line.length())
  }
}

///|
pub fn Cursor::index(self : Cursor) -> Int32 {
  index_at(self.line, self.pos)
}

///|
pub fn Cursor::current(self : Cursor) -> StringView {
  let a = index_at(self.line, self.start)
  self.line.unsafe_view(start=a, end=index_at(self.line, self.pos).max(a))
}

///|
pub fn Cursor::literal(self : Cursor, word : String) -> Bool {
  let a = self.index()
  let n = word.length()
  if index_at(self.line, self.pos + n) - a == n &&
    self.line.unsafe_range_equal(start=a, word, other_start=0, len=n) {
    self.pos += n
    true
  } else {
    false
  }
}

///|
pub fn Cursor::eat_space(self : Cursor) -> Bool {
  if self.line.get(self.pos) is Some(n) && @tokenizer.is_space(n) {
    self.pos = @tokenizer.whitespace_end(self.line, self.pos)
    true
  } else {
    false
  }
}

///|
/// Closing delimiters use the complete opening token, including an
/// independently supplied token start in an embedded editor stream.
pub fn Cursor::finish_string(self : Cursor, delimiter : String) -> Bool {
  while self.pos < self.line.length() {
    while self.line.get(self.pos) is Some(n) && !(n is ('"' | '\'')) {
      self.pos += 1
    }
    if self.literal(delimiter) {
      return true
    }
    if self.pos < self.line.length() {
      self.pos += 1
    }
  }
  false
}

///|
fn digits(line : String, i : Int32) -> Int32 {
  @lexer.take_while(line, i, c => c is ('0'..<='9'))
}

///|
pub fn Cursor::number(self : Cursor, float_suffix~ : Bool = true) -> Bool {
  let line = self.line
  let i = self.index()
  let first = line.get(i)
  if !(first is Some('0'..<='9' | '.' | '&')) {
    return false
  }
  let whole = if i >= self.digit_start && i < self.digit_end {
    self.digit_end
  } else {
    let end = digits(line, i)
    self.digit_start = i
    self.digit_end = end
    end
  }
  if line.get(whole) == Some('.') {
    let fraction = digits(line, whole + 1)
    if whole > i || fraction > whole + 1 {
      let suffix = line.get(fraction)
      let f = float_suffix &&
        (suffix == Some('F') || (fraction > whole + 1 && suffix == Some('f')))
      self.pos += fraction - i + (if f { 1 } else { 0 })
      if line.get(self.pos) is Some('j' | 'J') {
        self.pos += 1
      }
      return true
    }
  }
  if first == Some('&') &&
    line.get(i + 1) is Some('H' | 'h' | 'O' | 'o' as radix) {
    let end = @lexer.take_while(line, i + 2, c => {
      if radix is ('H' | 'h') {
        c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
      } else {
        c is ('0'..<='7')
      }
    })
    if end == i + 2 {
      return false
    }
    self.pos += end - i
  } else if first is Some('1'..<='9') {
    self.pos += whole - i + (if line.get(whole) == Some('F') { 1 } else { 0 })
    if line.get(self.pos) is Some('j' | 'J') {
      self.pos += 1
    }
  } else if first == Some('0') &&
    !(line.get(i + 1) is Some('0'..<='9' | 'x' | 'X')) {
    self.pos += 1
  } else {
    return false
  }
  if line.get(self.pos) is Some('L' | 'l') {
    self.pos += 1
  }
  true
}

///|
pub fn ident_end(line : String, i : Int32) -> Int32 {
  @lexer.take_while(line, i, @lexer.ascii_word)
}

///|
/// VBScript rejects numeric-looking identifiers, including chains of dots.
/// Consecutive unsuccessful candidates share the same physical run.
pub fn Cursor::dotted_digits_end(self : Cursor, i : Int32) -> Int32 {
  if i >= self.dotted_start && i < self.dotted_end {
    return self.dotted_end
  }
  self.dotted_start = i
  self.dotted_end = @lexer.take_while(self.line, i, c => c is ('0'..<='9' | '.'))
  self.dotted_end
}

///|
/// Long rejected numeric runs produce short tokens. Their remaining lookahead
/// can be reused by another editor callback on this physical input.
pub fn Cursor::has_numeric_lookahead(self : Cursor) -> Bool {
  self.pos >= self.dotted_start &&
  self.pos < self.dotted_end &&
  self.dotted_end - self.dotted_start >= 32
}

///|
pub fn Cursor::resume_numeric(
  self : Cursor,
  line : String,
  pos~ : Int32,
  start~ : Int32,
) -> Cursor {
  if self.pos == pos && physical_equal(line, self.line) {
    self.start = start
    return self
  }
  Cursor::new(line, pos~, start~)
}
