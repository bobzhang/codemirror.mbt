// Selection objects are immutable. A selection is one or more
// non-overlapping (and non-touching) ranges, sorted, and an integer that
// indicates which one is the primary selection.

///|
pub using @selection {type Range}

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
  normalize_ranges(ranges, prim_index, may_touch)
}

///|
/// `normalize_selection` with the editor's `selectionsMayTouch` option given
/// directly.
fn normalize_ranges(
  ranges : Array[Range],
  prim_index : Int32,
  may_touch : Bool,
) -> Selection {
  let primary = @selection.normalize_ranges_in_place(
    ranges,
    primary_index=prim_index,
    allow_touching=may_touch,
  ).unwrap()
  Selection::new(ranges, primary)
}

///|
pub fn simple_selection(anchor : Pos, head? : Pos) -> Selection {
  Selection::new([Range::new(anchor, head.unwrap_or(anchor))], 0)
}
