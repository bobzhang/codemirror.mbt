///|
priv struct Cursor {
  string : String
  mut pos : Int32
  mut start : Int32
  physical : StringView
  line_start : Int32
  closing_delimiter : (String, Int32) -> (Int32?, Bool)
  find_literal : (String, Int32) -> Int32?
  whitespace_end : () -> Int32
  column : () -> Int32
  indentation : () -> Int32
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
fn Cursor::current(self : Cursor) -> String {
  let from = slice_index(self.string, self.start)
  let end = slice_index(self.string, self.pos)
  self.string.unsafe_view(start=from, end=end.max(from)).to_owned()
}

///|
fn Cursor::next(self : Cursor) -> UInt16? {
  let ch = self.string.get(self.pos)
  match ch {
    Some(c) => self.pos += (self.width)(c)
    None if self.pos < self.string.length() => self.pos += 1
    None => ()
  }
  ch
}

///|
fn Cursor::eat(self : Cursor, c : UInt16) -> Bool {
  if self.string.get(self.pos) == Some(c) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn Cursor::eat_word(self : Cursor, conf : Conf) -> Bool {
  let start = self.pos
  while self.pos >= 0 &&
        self.pos < self.string.length() &&
        (conf.word_at)(self.string, self.pos) {
    self.pos += (self.width)(self.string[self.pos])
  }
  self.pos > start
}

///|
fn Cursor::eat_space(self : Cursor) -> Bool {
  let start = self.pos
  if start < 0 || start >= self.string.length() {
    return false
  }
  self.pos = @tokenizer.whitespace_end(self.string, start)
  self.pos > start
}

///|
fn Cursor::eat_prefix(self : Cursor, prefix : String) -> Bool {
  let start = slice_index(self.string, self.pos)
  let end = slice_index(self.string, self.pos + prefix.length())
  if end - start == prefix.length() && starts_at(self.string, start, prefix) {
    self.pos += prefix.length()
    true
  } else {
    false
  }
}

///|
fn starts_at(line : String, pos : Int32, literal : String) -> Bool {
  pos >= 0 &&
  pos <= line.length() &&
  literal.length() <= line.length() - pos &&
  line.unsafe_view(start=pos, end=pos + literal.length()) == literal[:]
}

///|
fn word_at(line : String, pos : Int32, literal : String) -> Bool {
  starts_at(line, pos, literal) &&
  !(line.get(pos + literal.length()) is Some(c) && @lexer.ascii_word(c))
}

///|
fn default_word(line : String, pos : Int32) -> Bool {
  line.get(pos) is Some(c) && (c >= 0x00A1 || c == '$' || @lexer.ascii_word(c))
}

///|
fn Cursor::after_spaces(self : Cursor) -> Int32 {
  @tokenizer.whitespace_end(self.string, slice_index(self.string, self.pos))
}

///|
fn Cursor::blank(self : Cursor) -> Bool {
  self.after_spaces() == self.string.length()
}

///|
fn Cursor::word_after(self : Cursor) -> Bool {
  self.string.get(self.after_spaces()) is Some(c) && @lexer.ascii_word(c)
}

///|
fn Cursor::prop_colon(self : Cursor) -> Bool {
  self.string.get(self.after_spaces()) == Some(':')
}

///|
fn Cursor::typearg(self : Cursor) -> Bool {
  self.string.get(self.after_spaces()) is Some('?' | ':')
}

///|
fn Cursor::colon_after(self : Cursor) -> Int32? {
  let after = self.after_spaces()
  if self.string.get(after) == Some(':') {
    let end = @tokenizer.whitespace_end(self.string, after + 1)
    Some(self.pos + (end - slice_index(self.string, self.pos)))
  } else {
    None
  }
}

///|
fn Cursor::is_after(self : Cursor) -> Bool {
  let from = self.after_spaces()
  let end = @lexer.take_while(self.string, from, @lexer.ascii_word)
  let next = @tokenizer.whitespace_end(self.string, end)
  end > from && next > end && word_at(self.string, next, "is")
}

///|
fn Cursor::class_member(self : Cursor) -> Bool {
  let start = slice_index(self.string, self.pos)
  for i in start..<self.string.length() {
    guard @tokenizer.is_space(self.string[i]) else { break }
    let next = if self.string.get(i + 1) == Some('#') { i + 2 } else { i + 1 }
    if default_word(self.string, next) {
      return true
    }
  }
  false
}

///|
fn Cursor::ts_type_args(self : Cursor) -> Bool {
  let line = self.string
  let mut inside = false
  for i in slice_index(line, self.pos)..<line.length() {
    match line[i] {
      '<' if inside => return false
      '<' => inside = true
      '>' if inside => inside = false
      '>' =>
        return line.get(@tokenizer.whitespace_end(line, i + 1)) == Some('(')
      _ => ()
    }
  }
  false
}

///|
fn Cursor::physical_start(self : Cursor) -> Int32 {
  let offset = self.physical.start_offset()
  offset + self.start.min(@int.MAX_VALUE - offset)
}
