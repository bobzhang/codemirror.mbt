///|
/// An immutable source line shared by an outer language and its embedded
/// readers. Offsets count UTF-16 units. A virtual start hides its prefix from
/// column and indentation, after tabs expand from the physical column zero.
pub struct Line {
  text : String
  start : Int32
  priv origin_column : Int32
  priv tab_size : Int32
  priv indentation : Int32
  priv mut last_offset : Int32
  priv mut last_column : Int32
}

///|
/// The optional virtual start is a UTF-16 offset in the line.
pub fn Line::new(
  text : String,
  tab_size~ : Int32 = 8,
  start~ : Int32 = 0,
) -> Line {
  let size = if tab_size == 0 { 8 } else { tab_size }
  let start = start.max(0).min(text.length())
  let prefix = whitespace_end(text, 0)
  let mut column = 0
  let mut indent = 0
  let mut origin = 0
  for i in 0..<start.max(prefix) {
    column += if text[i] == '\t' { size - column % size } else { 1 }
    if i + 1 == prefix {
      indent = column
    }
    if i + 1 == start {
      origin = column
    }
  }
  {
    text,
    start,
    origin_column: origin,
    tab_size: size,
    indentation: indent - origin,
    last_offset: 0,
    last_column: 0,
  }
}

///|
/// The visual width of this line's leading ECMAScript whitespace.
pub fn Line::indentation(self : Line) -> Int32 {
  self.indentation
}

///|
/// The visual column of a UTF-16 offset. Consecutive forward calls scan each
/// code unit once, even when several embedded readers share the line.
pub fn Line::column(self : Line, offset : Int32) -> Int32 {
  let offset = offset.max(0).min(self.text.length())
  if offset < self.last_offset {
    self.last_offset = 0
    self.last_column = 0
  }
  for i in self.last_offset..<offset {
    self.last_column += if self.text[i] == '\t' {
      self.tab_size - self.last_column % self.tab_size
    } else {
      1
    }
  }
  self.last_offset = offset
  self.last_column - self.origin_column
}
