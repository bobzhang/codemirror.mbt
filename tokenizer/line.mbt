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
  mut searches : Map[(String, Bool), DelimiterHits]?
  mut backslashes : Array[(Int32, Int32)]?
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
      tab_size: size,
      indentation: indent - origin,
      whitespace_end: prefix,
      searches: None,
      backslashes: None,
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
  for i in physical.last_offset..<offset {
    physical.last_column += if physical.text[i] == '\t' {
      physical.tab_size - physical.last_column % physical.tab_size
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
/// Offset of the physical line's first non-whitespace code unit, relative to
/// this segment. A negative value places it before the embedded fragment.
pub fn Line::whitespace_end(self : Line) -> Int32 {
  self.columns.whitespace_end - self.offset
}

///|
/// Find a nonempty literal at or after a UTF-16 offset, within this fragment.
/// Embedded readers of one physical line share forward delimiter searches.
/// Set shared=false for a progressive reader restricted to its current segment.
pub fn Line::find_literal(
  self : Line,
  needle : String,
  from : Int32,
  shared~ : Bool = true,
) -> Int32? {
  if shared {
    return self.cached_find(needle, from, false)
  }
  guard !needle.is_empty() && from >= 0 && from <= self.text.length() else {
    return None
  }
  self.text
  .unsafe_view(start=from, end=self.text.length())
  .find(needle[:])
  .map(i => from + i)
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
  shared~ : Bool = true,
) -> (Int32?, Bool) {
  let text = self.text
  guard !needle.is_empty() && from >= 0 && from <= text.length() else {
    return (None, false)
  }
  if !shared || needle[0] == '\\' {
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
