///|
pub struct Range {
  anchor : Pos
  head : Pos
  mut goal_column : Double?
}

///|
#alias(new, pending_deprecated="Use `Range(...)` instead")
pub fn Range::Range(anchor : Pos, head : Pos) -> Range {
  { anchor, head, goal_column: None, }
}

///|
/// Remember the horizontal target used by the editor for vertical movement.
pub fn Range::set_goal_column(self : Range, column : Double) -> Unit {
  self.goal_column = Some(column)
}

///|
/// Move both endpoints through an edit and preserve the selection direction.
pub fn Replacement::map_range(self : Replacement, range : Range) -> Range {
  if self.from == self.to && self.end == self.from {
    return range
  }
  Range::new(self.map_pos(range.anchor), self.map_pos(range.head))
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
