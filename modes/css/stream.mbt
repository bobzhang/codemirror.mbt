// Embedded CSS can receive a token start before the current cursor. Keep the
// physical stream limits for character reads and the slice origin for matches.

///|
priv struct Stream {
  line : String
  mut pos : Int32
  mut start : Int32
  width : (UInt16) -> Int32
  slice : (Int32, Int32) -> String
  closing_delimiter : (String, Int32) -> (Int32?, Bool)
  find_literal : (String, Int32) -> Int32?
  lowercase : (String) -> String
  indentation : () -> Int32
}

///|
fn Stream::current(self : Stream) -> String {
  (self.slice)(self.start, self.pos)
}

///|
fn Stream::lower_word(self : Stream) -> String {
  (self.lowercase)(self.current())
}

///|
fn Stream::next(self : Stream) -> UInt16? {
  if self.pos < 0 {
    // charAt at a negative index is empty, which matches no CSS delimiter.
    self.pos += 1
    Some(0)
  } else if self.line.get(self.pos) is Some(c) {
    self.pos += (self.width)(c)
    Some(c)
  } else {
    None
  }
}

///|
fn Stream::origin(self : Stream) -> Int32 {
  if self.pos < 0 {
    (self.line.length() + self.pos).max(0)
  } else {
    self.pos.min(self.line.length())
  }
}

///|
fn Stream::eat(self : Stream, c : UInt16) -> Bool {
  if self.line.get(self.pos) == Some(c) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn Stream::skip(self : Stream, accept : (UInt16) -> Bool) -> Unit {
  if self.pos >= 0 && self.pos < self.line.length() {
    self.pos = @lexer.take_while(self.line, self.pos, accept)
  }
}

///|
fn Stream::eat_space(self : Stream) -> Bool {
  let pos = self.pos
  self.skip(@tokenizer.is_space)
  self.pos > pos
}

///|
fn Stream::nonspace(self : Stream) -> Int32 {
  @tokenizer.whitespace_end(self.line, self.origin())
}

///|
fn Stream::property_colon(self : Stream) -> Bool {
  let pos = self.nonspace()
  self.line.get(pos) == Some(':') &&
  (
    self.line.get(pos + 1) is None ||
    (self.line.get(pos + 1) is Some(c) && @tokenizer.is_space(c))
  )
}

///|
fn word_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('\\' | '-')
}

///|
fn ident_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c == '-'
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn unit_char(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('.' | '%')
}

///|
fn hex_color(word : String) -> Bool {
  word.get(0) == Some('#') &&
  word.length() is (4 | 5 | 7 | 9) &&
  @lexer.take_while(word, 1, c => digit(c) || c is ('A'..<='F' | 'a'..<='f')) ==
  word.length()
}

///|
fn less_at_rule(line : String, pos : Int32) -> Bool {
  // The regex ends at an ASCII word boundary, including before another dash.
  for
    name in [
      "charset", "document", "font-face", "import", "keyframes", "-moz-keyframes",
      "-ms-keyframes", "-o-keyframes", "-webkit-keyframes", "media", "namespace",
      "page", "supports",
    ] {
    let end = pos + name.length()
    if end <= line.length() &&
      !(line.get(end) is Some(c) && @lexer.ascii_word(c)) {
      let ok = for i in 0..<name.length() {
        let c = line[pos + i]
        let lower = if c is ('A'..<='Z') {
          (c.to_int() + 32).to_uint16()
        } else {
          c
        }
        guard lower == name[i] else { break false }
      } nobreak {
        true
      }
      if ok {
        return true
      }
    }
  }
  false
}
