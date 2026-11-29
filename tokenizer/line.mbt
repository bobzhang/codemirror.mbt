///|
/// An immutable source line shared by an outer language and its embedded
/// readers. Offsets count UTF-16 units. A virtual start hides its prefix from
/// column and indentation, after tabs expand from the physical column zero.
pub struct Line {
  text : String
  start : Int32
  priv offset : Int32
  priv columns : Columns
}

///|
priv struct Columns {
  text : String
  origin_column : Int32
  tab_size : Int32
  indentation : Int32
  whitespace_end : Int32
  mut last_offset : Int32
  mut last_column : Int32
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
    offset: 0,
    columns: {
      text,
      origin_column: origin,
      tab_size,
      indentation: indent - origin,
      whitespace_end: prefix,
      last_offset: 0,
      last_column: 0,
    },
  }
}

///|
/// The visual width of this line's leading ECMAScript whitespace.
pub fn Line::indentation(self : Line) -> Int32 {
  self.columns.indentation
}

///|
/// The visual column of a UTF-16 offset. Consecutive forward calls scan each
/// code unit once, even when several embedded readers share the line.
pub fn Line::column(self : Line, offset : Int32) -> Int32 {
  let offset = self.offset + offset.max(0).min(self.text.length())
  let physical = self.columns
  if offset < physical.last_offset {
    physical.last_offset = 0
    physical.last_column = 0
  }
  let size = if physical.tab_size == 0 { 8 } else { physical.tab_size }
  for i in physical.last_offset..<offset {
    physical.last_column += if physical.text[i] == '\t' {
      size - physical.last_column % size
    } else {
      1
    }
  }
  physical.last_offset = offset
  physical.last_column - physical.origin_column
}

///|
/// Read an embedded fragment using local offsets while keeping its physical
/// indentation, tab stops and start-of-line tests. Only the fragment is copied.
pub fn Line::segment(self : Line, from : Int32, to : Int32) -> Line {
  let view = self.text.clamped_view(start=from, end=to)
  let from = view.start_offset()
  {
    text: view.to_owned(),
    start: self.start - from,
    offset: self.offset + from,
    columns: self.columns,
  }
}

///|
/// A view of this fragment backed by the physical line. Its start offset
/// and backing text support lookbehind without allocating a prefix.
pub fn Line::physical_view(self : Line) -> StringView {
  self.columns.text.unsafe_view(
    start=self.offset,
    end=self.offset + self.text.length(),
  )
}

///|
/// Offset of the physical line's first non-whitespace code unit, relative to
/// this segment. A negative value places it before the embedded fragment.
pub fn Line::whitespace_end(self : Line) -> Int32 {
  self.columns.whitespace_end - self.offset
}

///|
/// Tab width used for this line's visual columns and embedded readers.
pub fn Line::tab_size(self : Line) -> Int32 {
  self.columns.tab_size
}
