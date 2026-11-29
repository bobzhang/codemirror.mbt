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
  mut space_run : (Int32, Int32)
  mut searches : Map[(String, Bool), DelimiterHits]?
  mut backslashes : Array[(Int32, Int32)]?
  mut scanned : Int32
  // Physical offset after each tab and the extra width accumulated there.
  tabs : Array[(Int32, Int32)]
}

///|
/// Compute a physical column. A clipped or negative offset outside the line
/// has one column per additional code unit, as in an editor StringStream.
fn Columns::at(self : Columns, offset : Int32) -> Int32 {
  let end = offset.clamp(min=0, max=self.text.length())
  let size = if self.tab_size == 0 { 8 } else { self.tab_size }
  let mut extra = self.tabs.last().map(t => t.1).unwrap_or(0)
  if end > self.scanned {
    for i in self.scanned..<end {
      if self.text[i] == '\t' {
        extra += size - (i + extra) % size - 1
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
    tab_size,
    space_run: (0, 0),
    searches: None,
    backslashes: None,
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
  self.columns.at(
    (self.offset + offset).clamp(min=0, max=self.offset + self.text.length()),
  ) -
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
    None => {
      let limit = end - self.offset
      let origin = if self.start > limit {
        self.columns.at(end) + (self.start - limit)
      } else {
        self.origin_column
      }
      (origin, self.indentation_end.min(end))
    }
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
    text: if from == 0 && view.length() == self.text.length() {
      self.text
    } else {
      view.to_owned()
    },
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

///|
/// Find a nonempty literal at or after a UTF-16 offset, within this fragment.
/// Embedded readers of one physical line share forward delimiter searches.
pub fn Line::find_literal(self : Line, needle : String, from : Int32) -> Int32? {
  self.cached_find(needle, from, false)
}

///|
priv struct DelimiterHits {
  mut offsets : Array[Int32]
  mut origin : Int32
  mut finished : Bool
}

///|
fn Line::cached_find(
  self : Line,
  needle : String,
  from : Int32,
  unescaped : Bool,
) -> Int32? {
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
  let key = (needle, unescaped)
  let index = match searches.get(key) {
    Some(found) => found
    None => {
      let fresh = { offsets: [], origin: start, finished: false, }
      searches[key] = fresh
      fresh
    }
  }
  // Start where the first caller reads. Only a rewind across that origin
  // needs the earlier part; fill it once without disturbing later offsets.
  if start < index.origin {
    let earlier = []
    for cursor = 0; cursor < index.origin; {
      guard next_occurrence(physical.text, needle, cursor, 0, unescaped)
        is Some(i) &&
        i < index.origin else {
        break
      }
      earlier.push(i)
      continue i + 1
    }
    earlier.append(index.offsets)
    index.offsets = earlier
    index.origin = 0
  }
  let hit = if index.offsets.last() is Some(last) && start <= last {
    let i = match index.offsets.binary_search(start) {
      Ok(i) | Err(i) => i
    }
    Some(index.offsets[i])
  } else {
    let mut cursor = index.offsets
      .last()
      .map(i => i + 1)
      .unwrap_or(index.origin)
    while !index.finished {
      match next_occurrence(physical.text, needle, cursor, 0, unescaped) {
        Some(i) => {
          index.offsets.push(i)
          if i >= start {
            break Some(i)
          }
          cursor = i + 1
        }
        None => index.finished = true
      }
    } nobreak {
      None
    }
  }
  match hit {
    Some(i) if i - self.offset <= self.text.length() - needle.length() =>
      Some(i - self.offset)
    _ => None
  }
}

///|
// Locate the run containing the code unit before pos. The same run can end
// many overlapping fragments or contain the starts of several child readers.
fn Columns::backslash_run(self : Columns, pos : Int32) -> (Int32, Int32) {
  guard pos > 0 && self.text[pos - 1] == '\\' else { return (pos, pos) }
  let runs = match self.backslashes {
    Some(known) => known
    None => {
      let runs = []
      for i = 0; i < self.text.length(); {
        guard self.text
          .unsafe_view(start=i, end=self.text.length())
          .find_code_unit('\\')
          is Some(delta) else {
          break
        }
        let start = i + delta
        let mut end = start + 1
        while end < self.text.length() && self.text[end] == '\\' {
          end += 1
        }
        runs.push((start, end))
        continue end
      }
      self.backslashes = Some(runs)
      runs
    }
  }
  let i = match runs.binary_search_by(run => run.1.compare(pos)) {
    Ok(i) | Err(i) => i
  }
  runs[i]
}

///|
fn escaped_at(line : String, from : Int32, pos : Int32) -> Bool {
  let mut i = pos
  while i > from && line[i - 1] == '\\' {
    i -= 1
  }
  (pos - i) % 2 == 1
}

///|
fn next_occurrence(
  line : String,
  needle : String,
  pos : Int32,
  origin : Int32,
  unescaped : Bool,
) -> Int32? {
  for i = pos; i <= line.length(); {
    guard line.unsafe_view(start=i, end=line.length()).find(needle[:])
      is Some(delta) else {
      return None
    }
    let hit = i + delta
    if !unescaped || !escaped_at(line, origin, hit) {
      return Some(hit)
    }
    continue hit + 1
  }
  None
}

///|
/// Find the first literal closer that follows an even number of backslashes.
/// When there is no closer, the boolean reports an unmatched final backslash.
pub fn closing_delimiter(
  line : String,
  needle : String,
  from : Int32,
) -> (Int32?, Bool) {
  guard !needle.is_empty() && from >= 0 && from <= line.length() else {
    return (None, false)
  }
  let hit = next_occurrence(line, needle, from, from, true)
  (hit, hit is None && escaped_at(line, from, line.length()))
}

///|
/// Share closing-delimiter searches across embedded readers on an immutable
/// line. Escape parity starts at the caller's offset, including inside a run.
pub fn Line::closing_delimiter(
  self : Line,
  needle : String,
  from : Int32,
) -> (Int32?, Bool) {
  let text = self.text
  guard !needle.is_empty() && from >= 0 && from <= text.length() else {
    return (None, false)
  }
  if needle[0] == '\\' {
    return closing_delimiter(text, needle, from)
  }
  let start = self.offset + from
  let mut scan = from
  if start > 0 && self.columns.text[start - 1] == '\\' {
    // Only the first non-backslash following our origin can disagree with
    // the physical-line parity. Once past it, all later answers are shared.
    let (_, end) = self.columns.backslash_run(start)
    scan = (end - self.offset).min(text.length())
    if scan <= text.length() - needle.length() &&
      text.unsafe_range_equal(
        start=scan,
        needle,
        other_start=0,
        len=needle.length(),
      ) {
      if (scan - from) % 2 == 0 {
        return (Some(scan), false)
      }
      scan += 1
    }
  }
  let hit = self.cached_find(needle, scan, true)
  if hit is Some(_) {
    return (hit, false)
  }
  let end = self.offset + text.length()
  let (run_start, _) = self.columns.backslash_run(end)
  (None, (end - run_start.max(start)) % 2 == 1)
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

///|
/// The caller-supplied tab size, including zero, passed to embedded readers.
pub fn Line::tab_size(self : Line) -> Int32 {
  self.columns.tab_size
}
