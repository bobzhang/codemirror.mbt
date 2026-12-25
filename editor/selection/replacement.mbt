///|
/// The replaced interval in the original document and its end after the edit.
/// Columns count UTF-16 code units.
pub struct Replacement {
  from : Pos
  to : Pos
  end : Pos
}

///|
/// Build a replacement from either endpoint order and the inserted lines.
/// Both an empty array and a single empty line represent empty text.
#alias(new, pending_deprecated="Use `Replacement(...)` instead")
pub fn Replacement::Replacement(
  a : Pos,
  b : Pos,
  lines : ArrayView[String],
) -> Replacement {
  let (from, to) = if cmp(a, b) <= 0 { (a, b) } else { (b, a) }
  { from, to, end: from.after_insert(lines), }
}

///|
/// Position immediately after inserting the given lines at this position.
pub fn Pos::after_insert(self : Pos, lines : ArrayView[String]) -> Pos {
  match lines {
    [] => Pos::new(self.line, self.ch)
    [line] => Pos::new(self.line, self.ch + line.length())
    [.., last] => Pos::new(self.line + lines.length() - 1, last.length())
  }
}

///|
/// Move a cursor through the replacement. A covered cursor lands immediately
/// after the inserted text. An empty edit keeps its position and affinity.
pub fn Replacement::map_pos(self : Replacement, pos : Pos) -> Pos {
  if cmp(pos, self.from) < 0 || (self.from == self.to && self.end == self.from) {
    return pos
  }
  if cmp(pos, self.to) <= 0 {
    return Pos::new(self.end.line, self.end.ch)
  }
  let line = pos.line + (self.end.line - self.to.line)
  let ch = if pos.line == self.to.line {
    pos.ch + (self.end.ch - self.to.ch)
  } else {
    pos.ch
  }
  Pos::new(line, ch)
}
