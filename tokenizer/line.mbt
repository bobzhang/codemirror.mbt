///|
/// An immutable source line shared by an outer language and its embedded
/// readers. Offsets count UTF-16 units. A virtual start hides its prefix from
/// column and indentation, after tabs expand from the physical column zero.
pub struct Line {
  text : String
  start : Int32
  priv offset : Int32
  priv origin_column : Int32
  priv columns : Columns
}

///|
priv struct Columns {
  text : String
  tab_size : Int32
  indentation : Int32
  whitespace_end : Int32
  mut searches : Map[String, (Int32, Int32?)]?
  mut space_run : (Int32, Int32)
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
    origin_column: origin,
    columns: {
      text,
      tab_size: size,
      indentation: indent,
      whitespace_end: prefix,
      searches: None,
      last_offset: 0,
      space_run: (0, 0),
      last_column: 0,
    },
  }
}

///|
/// The visual width of this line's leading ECMAScript whitespace.
pub fn Line::indentation(self : Line) -> Int32 {
  if self.offset + self.text.length() < self.columns.whitespace_end {
    self.column(self.text.length())
  } else {
    self.columns.indentation - self.origin_column
  }
}

///|
/// The visual column of a UTF-16 offset. Consecutive forward calls scan each
/// code unit once, even when several embedded readers share the line.
pub fn Line::column(self : Line, offset : Int32) -> Int32 {
  let offset = (self.offset + offset)
    .max(0)
    .min(self.offset + self.text.length())
  let physical = self.columns
  if offset < physical.last_offset {
    physical.last_offset = 0
    physical.last_column = 0
  }
  for i in physical.last_offset..<offset {
    physical.last_column += if physical.text[i] == '\t' {
      physical.tab_size - physical.last_column % physical.tab_size
    } else {
      1
    }
  }
  physical.last_offset = offset
  physical.last_column - self.origin_column
}

///|
/// Read an embedded fragment using local offsets while keeping its physical
/// indentation, tab stops and start-of-line tests. Only the fragment is copied.
pub fn Line::segment(self : Line, from : Int32, to : Int32) -> Line {
  let view = self.text.clamped_view(start=from, end=to)
  let from = view.start_offset()
  let end = from + view.length()
  // A hidden prefix extending past a multiplex cutoff counts the missing
  // units as columns; physical tabs beyond the cutoff are not visible.
  let origin = if self.start > end {
    self.origin_column + self.column(end) + (self.start - end)
  } else {
    self.origin_column
  }
  {
    text: view.to_owned(),
    origin_column: origin,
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
  self.text.length().min(self.columns.whitespace_end - self.offset)
}

///|
/// Find a nonempty literal at or after a UTF-16 offset, within this fragment.
/// Embedded readers of one physical line share forward delimiter searches.
pub fn Line::find_literal(self : Line, needle : String, from : Int32) -> Int32? {
  guard !needle.is_empty() && from >= 0 && from <= self.text.length() else {
    return None
  }
  let physical = self.columns
  let searches = match physical.searches {
    Some(cached) => cached
    None => {
      let table = Map([])
      physical.searches = Some(table)
      table
    }
  }
  let start = self.offset + from
  let hit = match searches.get(needle) {
    Some((lo, found)) if lo <= start &&
      start <= found.unwrap_or(physical.text.length()) => found
    _ => {
      let found = physical.text
        .unsafe_view(start~, end=physical.text.length())
        .find(needle[:])
        .map(i => start + i)
      searches[needle] = (start, found)
      found
    }
  }
  match hit {
    Some(i) if i - self.offset <= self.text.length() - needle.length() =>
      Some(i - self.offset)
    _ => None
  }
}

///|
/// Start of the physical whitespace run immediately before this offset, relative
/// to the visible fragment. A negative result lies in the enclosing prefix.
pub fn Line::whitespace_start(self : Line, at : Int32) -> Int32 {
  let physical = self.columns
  let end = (self.offset + at).max(0).min(self.offset + self.text.length())
  let (lo, hi) = physical.space_run
  if lo <= end && end <= hi {
    return lo - self.offset
  }
  let mut i = end
  while i > 0 && is_space(physical.text[i - 1]) {
    if i == hi {
      i = lo
      break
    }
    i -= 1
  }
  physical.space_run = (i, end)
  i - self.offset
}
