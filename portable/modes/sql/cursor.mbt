///|
type UnitRule = (String, Int32) -> Bool

///|
priv struct Cursor {
  mut line : String
  mut start : Int32
  mut pos : Int32
  line_start : Int32
  lowercase : (String, Int32, Int32) -> String?
  column : () -> Int32
  indentation : () -> Int32
  foreign_hook : ((Cursor, Int32) -> String??)?
}

///|
fn Cursor::reset(
  self : Cursor,
  line : String,
  start : Int32,
  pos : Int32,
) -> Unit {
  self.line = line
  self.start = start
  self.pos = pos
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

///|
let line_terminators : FixedArray[UInt16] = ['\r', '\n', '\u2028', '\u2029']

///|
// Find the next nested opener or closer before a JavaScript line terminator.
// The overlap between windows also covers delimiters split across them.
fn comment_delimiter(line : String, from : Int32) -> Int32? {
  let n = line.length()
  let short = from + (n - from).min(64)
  for i in from..<short {
    let c = line[i]
    if line_break(c) {
      return None
    }
    if (c == '/' && line.get(i + 1) == Some('*')) ||
      (c == '*' && line.get(i + 1) == Some('/')) {
      return Some(i)
    }
  }
  for pos = short, size = 128; pos + 1 < n; {
    let end = pos + (n - pos).min(size)
    let view = line.unsafe_view(start=pos, end~)
    let open = view.find("/*").unwrap_or(view.length())
    let close = view.find("*/").unwrap_or(view.length())
    let first = open.min(close)
    let prefix = line.unsafe_view(start=pos, end=pos + first)
    for c in line_terminators {
      if prefix.find_code_unit(c) is Some(_) {
        return None
      }
    }
    if first < view.length() {
      return Some(pos + first)
    }
    continue end - 1, (size * 2).min(32768)
  } nobreak {
    None
  }
}

///|
fn Cursor::hex_string(self : Cursor) -> Bool {
  let at = slice_index(self.line, self.pos)
  guard self.line.get(at) == Some('\'') else { return false }
  let view = self.line[:]
  let end = view.length()
  for i in (at + 1)..<end {
    let c = view.unsafe_get(i).to_int()
    if c == '\''.to_int() {
      self.pos += i - at + 1
      return true
    }
    // Folding the ASCII case bit maps both hex letter ranges to a..f.
    if (c - '0'.to_int()).reinterpret_as_uint() > 9U &&
      ((c | 0x20) - 'a'.to_int()).reinterpret_as_uint() > 5U {
      return false
    }
  }
  false
}
