///|
pub struct Range {
  anchor : Pos
  head : Pos
  mut goal_column : Double?
}

///|
pub struct Selection {
  ranges : Array[Range]
  prim_index : Int32
}

///|
pub fn Selection::new(ranges : Array[Range], prim_index : Int32) -> Selection {
  { ranges, prim_index, }
}

///|
pub fn Selection::primary(self : Selection) -> Range {
  self.ranges[self.prim_index]
}

///|
pub fn Selection::ranges(self : Selection) -> Array[Range] {
  self.ranges
}

///|
pub fn Selection::prim_index(self : Selection) -> Int32 {
  self.prim_index
}

///|
pub fn Selection::equals(self : Selection, other : Selection) -> Bool {
  if physical_equal(self, other) {
    return true
  }
  if other.prim_index != self.prim_index ||
    other.ranges.length() != self.ranges.length() {
    return false
  }
  for i, here in self.ranges {
    let there = other.ranges[i]
    if !equal_cursor_pos(here.anchor, there.anchor) ||
      !equal_cursor_pos(here.head, there.head) {
      return false
    }
  }
  true
}

///|
pub fn Selection::deep_copy(self : Selection) -> Selection {
  Selection::new(
    self.ranges.map(r => Range::new(copy_pos(r.anchor), copy_pos(r.head))),
    self.prim_index,
  )
}

///|
pub fn Selection::something_selected(self : Selection) -> Bool {
  for r in self.ranges {
    if !r.empty() {
      return true
    }
  }
  false
}

///|
/// Index of the range containing `pos` (through `end`), or -1.
pub fn Selection::contains(self : Selection, pos : Pos, end? : Pos) -> Int32 {
  let end = end.unwrap_or(pos)
  for i, range in self.ranges {
    if cmp(end, range.from()) >= 0 && cmp(pos, range.to()) <= 0 {
      return i
    }
  }
  -1
}

///|
pub fn Range::new(anchor : Pos, head : Pos) -> Range {
  { anchor, head, goal_column: None, }
}

///|
pub fn Range::set_goal_column(self : Range, column : Double) -> Unit {
  self.goal_column = Some(column)
}

///|
/// Copy the range and its endpoints, preserving cursor affinity and measurements.
pub fn Range::copy(self : Range) -> Range {
  let anchor : Pos = { ..self.anchor, }
  let head = if physical_equal(self.anchor, self.head) {
    anchor
  } else {
    { ..self.head, }
  }
  { anchor, head, goal_column: self.goal_column, }
}

///|
pub fn Range::from(self : Range) -> Pos {
  min_pos(self.anchor, self.head)
}

///|
pub fn Range::to(self : Range) -> Pos {
  max_pos(self.anchor, self.head)
}

///|
pub fn Range::empty(self : Range) -> Bool {
  self.head.line == self.anchor.line && self.head.ch == self.anchor.ch
}

///|
pub fn Range::anchor(self : Range) -> Pos {
  self.anchor
}

///|
pub fn Range::head(self : Range) -> Pos {
  self.head
}

///|
pub fn Selection::from_ranges(
  ranges : Array[Range],
  prim_index : Int32,
) -> Selection {
  Selection::new(ranges, prim_index)
}

///|
/// Sort and merge a nonempty array of ranges in place. The primary index
/// refers to the input order. When touching is allowed, a nonempty range
/// may start at the end of the preceding range. Duplicate carets coalesce.
pub fn normalize_ranges_in_place(
  ranges : Array[Range],
  primary_index~ : Int32,
  allow_touching~ : Bool = false,
) -> Selection {
  let prim = ranges[primary_index]
  if ranges.length() == 1 {
    return Selection::new(ranges, 0)
  }
  ranges.sort_by((a, b) => cmp(a.from(), b.from()))
  // The normalized ranges occupy 0..=last. Compact in place so a long run
  // of overlapping ranges does not repeatedly shift the unread suffix.
  let mut last = 0
  let mut prim_index = if physical_equal(ranges[0], prim) { 0 } else { -1 }
  for i in 1..<ranges.length() {
    let cur = ranges[i]
    let prev = ranges[last]
    let diff = cmp(prev.to(), cur.from())
    if (if allow_touching && !cur.empty() { diff > 0 } else { diff >= 0 }) {
      let from = min_pos(prev.from(), cur.from())
      let to = max_pos(prev.to(), cur.to())
      let inv = if prev.empty() {
        physical_equal(cur.from(), cur.head)
      } else {
        physical_equal(prev.from(), prev.head)
      }
      ranges[last] = Range::new(
        if inv {
          to
        } else {
          from
        },
        if inv {
          from
        } else {
          to
        },
      )
    } else {
      last += 1
      if last != i {
        ranges[last] = cur
      }
    }
    if prim_index < 0 && physical_equal(cur, prim) {
      prim_index = last
    }
  }
  ranges.truncate(last + 1)
  Selection::new(ranges, prim_index)
}

///|
pub fn simple_selection(anchor : Pos, head? : Pos) -> Selection {
  Selection::new([Range::new(anchor, head.unwrap_or(anchor))], 0)
}
