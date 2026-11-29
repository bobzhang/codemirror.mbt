///|
/// An immutable source line shared by an outer language and its embedded
/// readers. Offsets count UTF-16 units. A virtual start hides its prefix from
/// column and indentation, after tabs expand from the physical column zero.
pub struct Line {
  text : String
  start : Int32
  priv offset : Int32
  priv origin_column : Int32
  priv indentation_end : Int32
  priv columns : Columns
}

///|
priv struct Columns {
  text : String
  tab_size : Int32
  mut scanned : Int32
  // Physical offset after each tab and the extra width accumulated there.
  tabs : Array[(Int32, Int32)]
}

///|
/// Compute a physical column. A clipped or negative offset outside the line
/// has one column per additional code unit, as in an editor StringStream.
fn Columns::at(self : Columns, offset : Int32) -> Int32 {
  let end = offset.clamp(min=0, max=self.text.length())
  let mut extra = self.tabs.last().map(t => t.1).unwrap_or(0)
  if end > self.scanned {
    for i in self.scanned..<end {
      if self.text[i] == '\t' {
        extra += self.tab_size - (i + extra) % self.tab_size - 1
        self.tabs.push((i + 1, extra))
      }
    }
    self.scanned = end
  } else if self.tabs.last() is Some(last) && end < last.0 {
    extra = match self.tabs.binary_search_by(t => t.0.compare(end)) {
      Ok(i) => self.tabs[i].1
      Err(i) => if i == 0 { 0 } else { self.tabs[i - 1].1 }
    }
  }
  offset + extra
}

///|
/// The optional virtual start is a signed UTF-16 offset. Embedding modes
/// can place it outside a short line. Each unit beyond either end has width one.
pub fn Line::new(
  text : String,
  tab_size~ : Int32 = 8,
  start~ : Int32 = 0,
) -> Line {
  let columns : Columns = {
    text,
    tab_size: if tab_size == 0 {
      8
    } else {
      tab_size
    },
    scanned: 0,
    tabs: [],
  }
  {
    text,
    start,
    offset: 0,
    origin_column: columns.at(start),
    indentation_end: whitespace_end(text, 0),
    columns,
  }
}

///|
/// The visual width of this line's leading ECMAScript whitespace.
pub fn Line::indentation(self : Line) -> Int32 {
  self.columns.at(self.indentation_end) - self.origin_column
}

///|
/// The visual column of a UTF-16 offset. Embedded fragments share the physical
/// tab index, including when an outer mode alternates between virtual origins.
pub fn Line::column(self : Line, offset : Int32) -> Int32 {
  self.columns.at(self.offset + offset.clamp(min=0, max=self.text.length())) -
  self.origin_column
}

///|
/// Read an embedded fragment with local offsets, inherited indentation
/// and the same physical tab stops.
pub fn Line::segment(self : Line, from : Int32, to : Int32) -> Line {
  self.fragment(from, to, None)
}

///|
/// Read an embedded fragment with a virtual start relative to this source.
/// Code units beyond its visible end each have width one.
pub fn Line::segment_with_start(
  self : Line,
  from : Int32,
  to : Int32,
  start : Int32,
) -> Line {
  self.fragment(from, to, Some(start))
}

///|
fn Line::fragment(
  self : Line,
  from : Int32,
  to : Int32,
  start : Int32?,
) -> Line {
  let view = self.text.clamped_view(start=from, end=to)
  let from = view.start_offset()
  let end = self.offset + from + view.length()
  let (origin, indent_end) = match start {
    None => (self.origin_column, self.indentation_end)
    Some(start) => {
      let limit = end - self.offset
      let origin = if start <= limit {
        self.columns.at(self.offset + start)
      } else {
        self.columns.at(end) + (start - limit)
      }
      (origin, self.indentation_end.min(end))
    }
  }
  {
    text: view.to_owned(),
    start: start.unwrap_or(self.start) - from,
    offset: self.offset + from,
    origin_column: origin,
    indentation_end: indent_end,
    columns: self.columns,
  }
}

///|
/// Offset of the physical line's first non-whitespace code unit, relative to
/// this segment. A negative value places it before the embedded fragment.
pub fn Line::whitespace_end(self : Line) -> Int32 {
  self.indentation_end - self.offset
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
