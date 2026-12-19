///|
/// An open construct an indenter remembers: a bracket, a statement, a
/// `case` body. `kind` is the language's own.
#derive(Eq, Hash, Debug)
pub struct Frame[K] {
  kind : K
  /// The indentation of the line that opened it.
  base : Int32
  /// The visual column of its opener.
  column : Int32
  /// Whether significant code followed the opener on its line (comments
  /// do not count), so that its contents align after the opener.
  aligned : Bool
}

///|
pub fn[K] Frame::new(
  kind : K,
  base~ : Int32,
  column~ : Int32,
  aligned~ : Bool,
) -> Frame[K] {
  { kind, base, column, aligned, }
}

///|
/// An immutable stack of frames. Stacks share their tails: `push`
/// allocates one cell, `pop` and `pop_to` allocate nothing. Equality and
/// hashing walk the stack without recursion, so deep stacks are safe, and
/// stop early at a shared tail.
enum Frames[K] {
  Bottom
  Cell(Frame[K], Int32, Frames[K])
}

///|
pub fn[K] Frames::empty() -> Frames[K] {
  Bottom
}

///|
pub fn[K] Frames::push(self : Frames[K], frame : Frame[K]) -> Frames[K] {
  Cell(frame, self.depth() + 1, self)
}

///|
/// The stack without its top frame; empty stays empty.
pub fn[K] Frames::pop(self : Frames[K]) -> Frames[K] {
  match self {
    Bottom => Bottom
    Cell(_, _, below) => below
  }
}

///|
pub fn[K] Frames::top(self : Frames[K]) -> Frame[K]? {
  match self {
    Bottom => None
    Cell(frame, _, _) => Some(frame)
  }
}

///|
/// The stack below the nearest frame whose kind satisfies `closes`, or the
/// stack unchanged when none does: a closer pops what it closes and every
/// frame left open above it, and a closer that closes nothing is ignored.
pub fn[K] Frames::pop_to(self : Frames[K], closes : (K) -> Bool) -> Frames[K] {
  let mut at = self
  while at is Cell(frame, _, below) {
    if closes(frame.kind) {
      return below
    }
    at = below
  }
  self
}

///|
pub fn[K] Frames::depth(self : Frames[K]) -> Int32 {
  match self {
    Bottom => 0
    Cell(_, depth, _) => depth
  }
}

///|
/// The frames from the top down.
pub fn[K] Frames::iter(self : Frames[K]) -> Iter[Frame[K]] {
  let mut at = self
  Iter(() => {
    match at {
      Bottom => None
      Cell(frame, _, below) => {
        at = below
        Some(frame)
      }
    }
  })
}

///|
pub impl[K : Eq] Eq for Frames[K] with fn equal(self, other) {
  let mut a = self
  let mut b = other
  while true {
    if physical_equal(a, b) {
      return true
    }
    match (a, b) {
      (Cell(x, m, below_a), Cell(y, n, below_b)) => {
        if m != n || x != y {
          return false
        }
        a = below_a
        b = below_b
      }
      _ => return false
    }
  }
  false
}

///|
pub impl[K : Hash] Hash for Frames[K] with fn hash_combine(self, hasher) {
  let mut at = self
  hasher.combine_int(self.depth())
  while at is Cell(frame, _, below) {
    hasher.combine(frame)
    at = below
  }
}

///|
pub impl[K : Debug] Debug for Frames[K] with fn to_repr(self) {
  Repr::array(self.iter().map(frame => Debug::to_repr(frame)).to_array())
}
