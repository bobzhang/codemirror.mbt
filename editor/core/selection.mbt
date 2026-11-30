// Selection objects are immutable. A selection is one or more
// non-overlapping (and non-touching) ranges, sorted, and an integer that
// indicates which one is the primary selection.

///|
pub fn Selection::new(ranges : Array[Range], prim_index : Int32) -> Selection {
  { ranges, prim_index, copied: false, }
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
/// Take an unsorted, potentially overlapping set of ranges, and build a
/// selection out of it. Consumes the ranges array.
pub fn normalize_selection(
  cm : Editor?,
  ranges : Array[Range],
  prim_index : Int32,
) -> Selection {
  let may_touch = match cm {
    Some(cm) => cm.options.selections_may_touch
    None => false
  }
  normalize_ranges_in_place(ranges, prim_index, may_touch)
}

///|
fn normalize_ranges_in_place(
  ranges : Array[Range],
  primary_index : Int32,
  may_touch : Bool,
) -> Selection {
  let prim = ranges[primary_index]
  if ranges.length() == 1 {
    return Selection::new(ranges, 0)
  }
  ranges.sort_by((a, b) => cmp(a.from(), b.from()))
  // The normalized prefix ends at last. Each unread range is visited once.
  let mut last = 0
  let mut prim_index = if physical_equal(ranges[0], prim) { 0 } else { -1 }
  for i in 1..<ranges.length() {
    let cur = ranges[i]
    let prev = ranges[last]
    let diff = cmp(prev.to(), cur.from())
    if (if may_touch && !cur.empty() { diff > 0 } else { diff >= 0 }) {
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
