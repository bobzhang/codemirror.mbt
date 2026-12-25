// Boxes in a host's line space.

///|
/// A rectangle in some coordinate system.
pub(all) struct Coords {
  mut left : Double
  mut right : Double
  mut top : Double
  mut bottom : Double
  mut other : Coords?
}

///|
#alias(new, pending_deprecated="Use `Coords(...)` instead")
pub fn Coords::Coords(
  left : Double,
  right : Double,
  top : Double,
  bottom : Double,
) -> Coords {
  { left, right, top, bottom, other: None, }
}

///|
pub fn Coords::left(self : Coords) -> Double {
  self.left
}

///|
pub fn Coords::right(self : Coords) -> Double {
  self.right
}

///|
pub fn Coords::top(self : Coords) -> Double {
  self.top
}

///|
pub fn Coords::bottom(self : Coords) -> Double {
  self.bottom
}

///|
pub fn Coords::other(self : Coords) -> Coords? {
  self.other
}
