///|
type UnitRule = (String, Int32) -> Bool

///|
priv struct Cursor {
  line : String
  mut start : Int32
  mut pos : Int32
  line_start : Int32
  lowercase : (Int32, Int32) -> String
  column : () -> Int32
  indentation : () -> Int32
  foreign_hook : ((Cursor, Int32) -> String??)?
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
fn Cursor::next(s : Cursor) -> UInt16? {
  let ch = s.line.get(s.pos)
  if s.pos < s.line.length() {
    s.pos += 1
  }
  ch
}

///|
fn Cursor::eat(s : Cursor, ch : UInt16) -> Bool {
  if s.line.get(s.pos) == Some(ch) {
    s.pos += 1
    true
  } else {
    false
  }
}

///|
fn Cursor::eat_space(s : Cursor) -> Bool {
  if s.line.get(s.pos) is Some(c) && @tokenizer.is_space(c) {
    s.pos = @tokenizer.whitespace_end(s.line, s.pos)
    true
  } else {
    false
  }
}

///|
fn Cursor::eat_while(s : Cursor, accepts : UnitRule) -> Bool {
  let start = s.pos
  while s.pos >= 0 && s.pos < s.line.length() && accepts(s.line, s.pos) {
    s.pos += 1
  }
  s.pos > start
}

///|
fn Cursor::literal(s : Cursor, word : String) -> Bool {
  let from = slice_index(s.line, s.pos)
  let to = slice_index(s.line, s.pos + word.length())
  if to - from == word.length() &&
    s.line.unsafe_range_equal(
      start=from,
      word,
      other_start=0,
      len=word.length(),
    ) {
    s.pos += word.length()
    true
  } else {
    false
  }
}

///|
fn Cursor::current_length(s : Cursor) -> Int32 {
  (slice_index(s.line, s.pos) - slice_index(s.line, s.start)).max(0)
}

///|
fn Cursor::prefix(s : Cursor, rule : Prefix) -> Bool {
  let from = slice_index(s.line, s.pos)
  // All rule openers are ASCII. Never align a signed/embedded raw offset
  // forward over a trailing surrogate when constructing the StringView.
  guard s.line.get(from) is Some(c) && c <= 0x7f else { return false }
  if rule.match_length(s.line[from:]) is Some(n) {
    s.pos += n
    true
  } else {
    false
  }
}

///|
fn word_unit(line : String, i : Int32) -> Bool {
  line.get(i) is Some(c) && @lexer.ascii_word(c)
}

///|
fn line_break(c : UInt16) -> Bool {
  c is ('\r' | '\n' | '\u2028' | '\u2029')
}
