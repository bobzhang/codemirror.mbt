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
  mut backslashes : @sorted_map.SortedMap[Int32, Int32]?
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
// An entry covers candidate starts [first, end). Its last candidate can be
// a hit; all earlier candidates in the interval are known misses.
priv struct CheckedStarts {
  first : Int32
  last_matches : Bool
}

///|
type DelimiterHits = @sorted_map.SortedMap[Int32, CheckedStarts]

///|
fn Line::cached_find(
  self : Line,
  needle : String,
  from : Int32,
  unescaped : Bool,
) -> Int32? {
  let width = needle.length()
  guard width > 0 && from >= 0 && from <= self.text.length() - width else {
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
  let limit = self.offset + (self.text.length() - width + 1)
  let ranges = searches.get_or_init((needle, unescaped), () => {
    @sorted_map.SortedMap([])
  })
  // Adjacent fragments can each test just one new start. Extend the previous
  // miss immediately so these sequential calls retain a single interval.
  let mut first = match ranges.get(start) {
    Some(previous) if !previous.last_matches => {
      ranges.remove(start)
      previous.first
    }
    _ => start
  }
  for pos = start {
    let next = ranges.first_gt(pos)
    let stop = next.map(entry => entry.1.first).unwrap_or(limit).min(limit)
    if pos < stop {
      // Include the tail of a needle starting at stop - 1. Its last unit is
      // inside this fragment, even when a different view established 'next'.
      let hit = next_occurrence(
        physical.text,
        needle,
        pos,
        stop + (width - 1),
        i => unescaped && escaped_at(physical.text, start, i),
      )
      if hit is Some(i) {
        ranges[i + 1] = { first, last_matches: true, }
        return Some(i - self.offset)
      }
    }
    match next {
      Some((end, checked)) if checked.first <= limit => {
        first = first.min(checked.first)
        if checked.last_matches || end >= limit {
          if first < checked.first {
            ranges[end] = { ..checked, first, }
          }
          return if checked.last_matches && end <= limit {
            Some(end - 1 - self.offset)
          } else {
            None
          }
        }
        // Join this known miss to the new interval as we continue forward.
        ranges.remove(end)
        continue end
      }
      _ => {
        ranges[limit] = { first, last_matches: false, }
        return None
      }
    }
  }
}

///|
// Find the contiguous backslashes touching a cursor within [lo, hi). A
// forward query needs only the part after its origin, and a trailing-parity
// query needs only the part before the visible end. Join observed intervals
// when a later lookup reaches them from either direction.
fn Columns::backslash_run(
  self : Columns,
  lo : Int32,
  pos : Int32,
  hi : Int32,
) -> (Int32, Int32) {
  guard (pos > lo && self.text[pos - 1] == '\\') ||
    (pos < hi && self.text[pos] == '\\') else {
    return (pos, pos)
  }
  let runs = match self.backslashes {
    Some(known) => known
    None => {
      let runs = @sorted_map.SortedMap([])
      self.backslashes = Some(runs)
      runs
    }
  }
  let known = match runs.first_ge(pos) {
    Some((end, start)) if start <= pos => (start, end)
    _ => (pos, pos)
  }
  let mut start = known.0
  let mut end = known.1
  if start <= lo && end >= hi {
    return (lo, hi)
  }
  while start > lo {
    let prev = runs.last_le(start)
    let bound = prev.map(r => r.0).unwrap_or(lo).max(lo)
    while start > bound && self.text[start - 1] == '\\' {
      start -= 1
    }
    guard prev is Some((right, left)) && start == right else { break }
    runs.remove(right)
    start = left
  }
  while end < hi {
    let next = runs.first_gt(end)
    let bound = next.map(r => r.1).unwrap_or(hi).min(hi)
    while end < bound && self.text[end] == '\\' {
      end += 1
    }
    guard next is Some((right, left)) && end == left else { break }
    runs.remove(right)
    end = right
  }
  if end != known.1 {
    runs.remove(known.1)
  }
  runs[end] = start
  (start.max(lo), end.min(hi))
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
  limit : Int32,
  escaped : (Int32) -> Bool,
) -> Int32? {
  for i = pos; i < limit; {
    guard line.unsafe_view(start=i, end=limit).find(needle[:]) is Some(delta) else {
      return None
    }
    let hit = i + delta
    if !escaped(hit) {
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
  let hit = next_occurrence(line, needle, from, line.length(), i => {
    escaped_at(line, from, i)
  })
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
  let end = self.offset + text.length()
  if from <= text.length() - needle.length() {
    // Only the first non-backslash can have different local and physical
    // escape parity. Inspect it from this query’s origin, then share the rest.
    let (_, after) = self.columns.backslash_run(start, start, end)
    if after == end {
      return (None, (end - start) % 2 == 1)
    }
    let at = after - self.offset
    if (after - start) % 2 == 0 &&
      at <= text.length() - needle.length() &&
      text.unsafe_range_equal(
        start=at,
        needle,
        other_start=0,
        len=needle.length(),
      ) {
      return (Some(at), false)
    }
    if self.cached_find(needle, at + 1, true) is Some(hit) {
      return (Some(hit), false)
    }
  }
  let (run_start, _) = self.columns.backslash_run(start, end, end)
  (None, (end - run_start) % 2 == 1)
}
