// A token call uses the editor's physical line and visual column callbacks.
// Embedded modes can supply a token start before the current cursor.

///|
priv struct Stream {
  line : String
  mut start : Int32
  line_start : Int32
  mut pos : Int32
  width : (UInt16) -> Int32
  slice : (Int32, Int32) -> String
  indentation : () -> Int32
  column : (() -> Int32)?
}

///|
fn Stream::sol(self : Stream) -> Bool {
  self.pos == self.line_start
}

///|
fn Stream::eol(self : Stream) -> Bool {
  self.pos >= self.line.length()
}

///|
fn Stream::current(self : Stream) -> String {
  (self.slice)(self.start, self.pos)
}

///|
fn Stream::advance(self : Stream) -> Unit {
  if self.line.get(self.pos) is Some(c) {
    self.pos += (self.width)(c)
  } else if self.pos < 0 {
    self.pos += 1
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
fn Stream::eat_space(self : Stream) -> Bool {
  let pos = self.pos
  if pos < 0 || pos >= self.line.length() {
    return false
  }
  self.pos = @tokenizer.whitespace_end(self.line, pos)
  self.pos > pos
}

///|
fn Stream::suffix_start(self : Stream) -> Int32 {
  if self.pos < 0 {
    (self.line.length() + self.pos).max(0)
  } else {
    self.pos.min(self.line.length())
  }
}

///|
type Matcher = (String, Int32) -> Int32?

///|
fn Stream::matches(
  self : Stream,
  pattern : Matcher,
  consume~ : Bool = true,
) -> Bool {
  guard pattern(self.line, self.suffix_start()) is Some(length) && length > 0 else {
    return false
  }
  if consume {
    self.pos += length
  }
  true
}

///|
fn Stream::match_str(
  self : Stream,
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
fn count_indent(line : String, tab : Int32) -> Int32 {
  let mut column = 0
  for i in 0..<line.length() {
    let unit = line[i]
    if !@tokenizer.is_space(unit) {
      break
    }
    column += if unit == '\t' { tab - column % tab } else { 1 }
  }
  column
}
