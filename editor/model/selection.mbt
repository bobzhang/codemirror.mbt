// Selection objects are immutable. A selection is one or more
// non-overlapping (and non-touching) ranges, sorted, and an integer that
// indicates which one is the primary selection.

///|
pub struct Selection {
  ranges : Array[Range]
  prim_index : Int32
  copied : Bool
}

///|
using @selection {type Pos, type Range, cmp, copy_pos, equal_cursor_pos}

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
/// `normalize_selection` with the editor's `selectionsMayTouch` option given
/// directly.
pub fn normalize_ranges(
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

///|
pub fn Selection::from_ranges(
  ranges : Array[Range],
  prim_index : Int32,
) -> Selection {
  Selection::new(ranges, prim_index)
}

///|
pub fn rebase_hist_sel_single(
  pos : Pos,
  from : Int32,
  to : Int32,
  diff : Int32,
  copy~ : Bool,
) -> Pos {
  if to < pos.line && diff != 0 {
    Pos::new(pos.line + diff, pos.ch)
  } else if from < pos.line && pos.line <= to {
    Pos::new(from, 0)
  } else if copy {
    copy_pos(pos)
  } else {
    pos
  }
}

///|
pub fn rebase_hist_selection(
  sub : Selection,
  from : Int32,
  to : Int32,
  diff : Int32,
) -> Selection {
  fn rebase(pos : Pos, copy : Bool) {
    rebase_hist_sel_single(pos, from, to, diff, copy~)
  }
  if !sub.copied {
    let ranges = sub.ranges.map(r => {
      Range::new(rebase(r.anchor, true), rebase(r.head, true))
    })
    return { ranges, prim_index: sub.prim_index, copied: true, }
  }
  if from == to && diff == 0 {
    return sub
  }
  let mut ranges = sub.ranges
  for k, range in sub.ranges {
    let anchor = rebase(range.anchor, false)
    let head = rebase(range.head, false)
    if !physical_equal(anchor, range.anchor) ||
      !physical_equal(head, range.head) {
      if physical_equal(ranges, sub.ranges) {
        ranges = ranges.copy()
      }
      let updated = Range::new(anchor, head)
      if range.goal_column is Some(goal) {
        updated.set_goal_column(goal)
      }
      ranges[k] = updated
    }
  }
  if physical_equal(ranges, sub.ranges) {
    return sub
  }
  { ..sub, ranges, }
}
