///|
priv struct Cursor {
  string : String
  mut start : Int32
  origin : Int32
  mut pos : Int32
}

///|
/// Delimiters and grammar classes in this mode are exclusively ASCII.
/// U+FFFF has the same (nonmatching) behavior as charAt outside the line.
fn Cursor::look(self : Cursor, offset : Int32) -> UInt16 {
  self.string.get(self.pos + offset).unwrap_or(0xFFFF)
}

///|
fn Cursor::next(self : Cursor) -> UInt16? {
  if self.pos >= self.string.length() {
    return None
  }
  let c = self.look(0)
  self.pos += 1
  Some(c)
}

///|
fn Cursor::eat(self : Cursor, c : UInt16) -> UInt16? {
  if self.string.get(self.pos) == Some(c) {
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

///|
fn Cursor::eat_if(self : Cursor, accept : (UInt16) -> Bool) -> UInt16? {
  if self.string.get(self.pos) is Some(c) && accept(c) {
    self.pos += 1
    Some(c)
  } else {
    None
  }
}

///|
fn Cursor::skip(self : Cursor, accept : (UInt16) -> Bool) -> Bool {
  let start = self.pos
  if start >= 0 && start < self.string.length() {
    self.pos = @lexer.take_while(self.string, start, accept)
  }
  self.pos > start
}

///|
fn Cursor::eat_space(self : Cursor) -> Bool {
  self.skip(@tokenizer.is_space)
}

///|
fn index(line : String, i : Int32) -> Int32 {
  if i < 0 {
    (line.length() + i).max(0)
  } else {
    i.min(line.length())
  }
}

///|
fn Cursor::slice_pos(self : Cursor) -> Int32 {
  index(self.string, self.pos)
}

///|
fn literal_at(line : String, pos : Int32, literal : String) -> Bool {
  pos >= 0 &&
  pos + literal.length() <= line.length() &&
  line.unsafe_range_equal(
    start=pos,
    literal,
    other_start=0,
    len=literal.length(),
  )
}

///|
fn Cursor::after_prefix(self : Cursor, drop : Int32) -> StringView {
  let lo = index(self.string, self.start)
  let hi = index(self.string, self.pos).max(lo)
  self.string.unsafe_view(start=(lo + drop).min(hi), end=hi)
}

///|
let longest_perl_word : Int32 = perl_words
  .keys()
  .fold(init=0, (n, word) => n.max(word.length()))

///|
fn Cursor::word_code(self : Cursor) -> Int32? {
  let view = self.after_prefix(0)
  guard !view.is_empty() &&
    view.length() <= longest_perl_word &&
    !view[0].is_trailing_surrogate() &&
    !view[view.length() - 1].is_leading_surrogate() else {
    return None
  }
  perl_words.get(view.to_owned())
}

///|
fn Cursor::suffix(self : Cursor, count : Int32) -> StringView {
  let n = self.string.length()
  let from = self.slice_pos()
  let len = if count < n { count } else { (n - self.pos + 1).max(0) }
  self.string.unsafe_view(start=from, end=(from + len).min(n))
}

///|
fn Cursor::after_match_operator(self : Cursor) -> Bool {
  for i = (self.pos - 2).min(self.string.length() - 1); i >= 0; i = i - 1 {
    let c = self.string[i]
    if !@tokenizer.is_space(c) {
      return c == '~'
    }
  }
  false
}

///|
fn exponent_end(line : String, i : Int32) -> Int32 {
  if line.get(i) == Some('e') {
    let from = if line.get(i + 1) is Some('+' | '-') { i + 2 } else { i + 1 }
    if line.get(from) is Some(c) && digit(c) {
      return @lexer.take_while(line, from + 1, digit)
    }
  }
  i
}

///|
fn number_end(line : String, pos : Int32) -> Int32? {
  guard line.get(pos) is Some(c) && (digit(c) || c is ('-' | '.')) else {
    return None
  }
  let begin = if c == '-' { pos + 1 } else { pos }
  let whole = if line.get(begin) is Some(u) && digit(u) {
    @lexer.take_while(line, begin + 1, c => digit(c) || c == '_')
  } else {
    begin
  }
  if line.get(whole) == Some('.') && line.get(whole + 1) is Some(u) && digit(u) {
    return Some(exponent_end(line, @lexer.take_while(line, whole + 2, digit)))
  }
  let plain = @lexer.take_while(line, begin.min(line.length()), digit)
  if plain > begin && line.get(plain) == Some('.') {
    return Some(@lexer.take_while(line, plain + 1, digit))
  }
  guard c != '-' && whole > pos else { return None }
  if c == '0' && line.get(pos + 1) is Some('x' | 'b' as base) {
    let end = @lexer.take_while(line, pos + 2, u => {
      u == '_' ||
      (if base == 'b' {
        u is ('0' | '1')
      } else {
        digit(u) || u is ('a'..<='f' | 'A'..<='F')
      })
    })
    if end > pos + 2 {
      return Some(end)
    }
  }
  Some(exponent_end(line, whole))
}

///|
/// Only a full operator run can match. A rewound parent may put the start of
/// its lookup key after the current cursor, even when its start is negative.
fn State::operator(self : State, stream : Cursor) -> Bool {
  let line = stream.string
  let p = stream.pos
  guard p >= 0 && p < line.length() else {
    return stream.word_code() is Some(_)
  }
  let start = index(line, stream.start)
  let mut end = p.max(start)
  while end - start <= longest_perl_word &&
        line.get(end) is Some(c) &&
        op_char(c) {
    end += 1
  }
  stream.pos = end
  if stream.word_code() is Some(_) {
    if p < start {
      // The operator run must reach the beginning of the key. One current
      // nonoperator in the gap suffices, including on edited or replaced text.
      let barrier = self.operator_barrier
      if p <= barrier && barrier < start && !op_char(line[barrier]) {
        stream.pos = p
        return false
      }
      for i in p..<start {
        if !op_char(line[i]) {
          self.operator_barrier = i
          stream.pos = p
          return false
        }
      }
    }
    return true
  }
  stream.pos = p
  false
}
