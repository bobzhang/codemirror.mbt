// A token call uses the editor's physical line and visual column callbacks.
// Embedded modes can supply a token start before the current cursor.

///|
priv struct Cursor {
  line : String
  mut start : Int32
  line_start : Int32
  mut pos : Int32
  width : (UInt16) -> Int32
  slice : (Int32, Int32) -> String
  indentation : () -> Int32
  column : (Int32) -> Int32
}

///|
fn Cursor::sol(self : Cursor) -> Bool {
  self.pos == self.line_start
}

///|
fn Cursor::eol(self : Cursor) -> Bool {
  self.pos >= self.line.length()
}

///|
fn Cursor::current(self : Cursor) -> String {
  (self.slice)(self.start, self.pos)
}

///|
fn Cursor::advance(self : Cursor) -> Unit {
  if self.line.get(self.pos) is Some(c) {
    self.pos += (self.width)(c)
  } else if self.pos < 0 {
    self.pos += 1
  }
}

///|
fn Cursor::eat(self : Cursor, c : UInt16) -> Bool {
  if self.line.get(self.pos) == Some(c) {
    self.pos += 1
    true
  } else {
    false
  }
}

///|
fn Cursor::eat_space(self : Cursor) -> Bool {
  let pos = self.pos
  if pos < 0 || pos >= self.line.length() {
    return false
  }
  self.pos = @tokenizer.whitespace_end(self.line, pos)
  self.pos > pos
}

///|
fn Cursor::suffix_start(self : Cursor) -> Int32 {
  if self.pos < 0 {
    (self.line.length() + self.pos).max(0)
  } else {
    self.pos.min(self.line.length())
  }
}

///|
fn Cursor::match_str(
  self : Cursor,
  text : String,
  consume~ : Bool = true,
) -> Bool {
  let len = text.length()
  // Raw editor literal matching slices both signed endpoints. Regex matching
  // slices only the start, so crossing index zero differs for a literal.
  let matches = if self.pos < 0 {
    (self.slice)(self.pos, self.pos + len) == text
  } else {
    let start = self.pos.min(self.line.length())
    len <= self.line.length() - start &&
    self.line.unsafe_range_equal(start~, text, other_start=0, len~)
  }
  if matches {
    if consume {
      self.pos += len
    }
    true
  } else {
    false
  }
}

///|
fn count_columns(
  line : String,
  start : Int32,
  end : Int32,
  col : Int32,
  tab : Int32,
) -> Int32 {
  let mut column = col
  for i in start..<end {
    column += if line[i] == '\t' { tab - column % tab } else { 1 }
  }
  column
}
