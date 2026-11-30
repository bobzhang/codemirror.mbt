///|
/// Position immediately after inserting the given lines at `from`.
pub fn replacement_end(from : Pos, text : ArrayView[String]) -> Pos {
  match text {
    [] => Pos::new(from.line, from.ch)
    [line] => Pos::new(from.line, from.ch + line.length())
    [.., last] => Pos::new(from.line + text.length() - 1, last.length())
  }
}

///|
/// Map both ends of every range through a replacement, then normalize any
/// ranges that now touch or overlap. Coordinates count UTF-16 code units.
/// The inserted text is split into lines. Both [] and [""] describe a deletion.
pub fn Selection::after_replace(
  self : Selection,
  from : Pos,
  to : Pos,
  text : ArrayView[String],
  allow_touching~ : Bool = false,
) -> Selection {
  let end = replacement_end(from, text)
  fn map_pos(pos : Pos) -> Pos {
    if cmp(pos, from) < 0 {
      return pos
    }
    if cmp(pos, to) <= 0 {
      return Pos::new(end.line, end.ch)
    }
    let line = pos.line + (end.line - to.line)
    let ch = if pos.line == to.line {
      pos.ch + (end.ch - to.ch)
    } else {
      pos.ch
    }
    Pos::new(line, ch)
  }
  let ranges = self.ranges.map(r => {
    Range::new(map_pos(r.anchor), map_pos(r.head))
  })
  normalize_ranges_in_place(
    ranges,
    primary_index=self.prim_index,
    allow_touching~,
  )
}

///|
/// Rebase a saved selection after an edit in a linked document. Copy it on
/// first use so the live selection and other history entries stay intact.
pub fn Selection::rebase_history_lines(
  self : Selection,
  from : Int32,
  to : Int32,
  diff : Int32,
) -> Selection {
  fn rebase(pos : Pos) {
    if to < pos.line {
      pos.line += diff
    } else if from < pos.line {
      pos.line = from
      pos.ch = 0
    }
  }
  let result = if self.copied {
    self
  } else {
    let copy = self.deep_copy()
    copy.copied = true
    copy
  }
  for range in result.ranges {
    rebase(range.anchor)
    rebase(range.head)
  }
  result
}
