///|
#derive(Eq, Debug)
pub(all) enum Sticky {
  Before
  After
}

///|
/// A position in the document. `x_rel`, `outside` and `hit_side` are only
/// meaningful for positions returned by coordinate lookups.
pub struct Pos {
  mut line : Int32
  mut ch : Int32
  sticky : Sticky?
  x_rel : Double
  outside : Int32
  mut hit_side : Bool
}

///|
pub fn Pos::new(line : Int32, ch : Int32, sticky? : Sticky) -> Pos {
  { line, ch, sticky, x_rel: 0.0, outside: 0, hit_side: false, }
}

///|
pub fn Pos::measured(
  line : Int32,
  ch : Int32,
  sticky : Sticky?,
  outside : Int32,
  x_rel : Double,
) -> Pos {
  { line, ch, sticky, x_rel, outside, hit_side: false, }
}

///|
pub fn Pos::mark_hit_side(self : Pos) -> Unit {
  self.hit_side = true
}

///|
pub fn Pos::to_string(self : Pos) -> String {
  "Pos(\{self.line}, \{self.ch})"
}

///|
pub impl Show for Pos with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub impl Eq for Pos with fn equal(a, b) {
  a.line == b.line && a.ch == b.ch
}

///|
/// Compare two positions: 0 if equal, negative if a < b, positive otherwise.
pub fn cmp(a : Pos, b : Pos) -> Int32 {
  let d = a.line - b.line
  if d != 0 {
    d
  } else {
    a.ch - b.ch
  }
}

///|
pub fn equal_cursor_pos(a : Pos, b : Pos) -> Bool {
  a.sticky == b.sticky && cmp(a, b) == 0
}

///|
pub fn copy_pos(x : Pos) -> Pos {
  Pos::new(x.line, x.ch)
}

///|
pub fn max_pos(a : Pos, b : Pos) -> Pos {
  if cmp(a, b) < 0 {
    b
  } else {
    a
  }
}

///|
pub fn min_pos(a : Pos, b : Pos) -> Pos {
  if cmp(a, b) < 0 {
    a
  } else {
    b
  }
}

///|
pub fn Pos::line(self : Pos) -> Int32 {
  self.line
}

///|
pub fn Pos::ch(self : Pos) -> Int32 {
  self.ch
}

///|
pub fn Pos::sticky(self : Pos) -> Sticky? {
  self.sticky
}

///|
pub fn Pos::x_rel(self : Pos) -> Double {
  self.x_rel
}

///|
pub fn Pos::outside(self : Pos) -> Int32 {
  self.outside
}

///|
pub fn Pos::hit_side(self : Pos) -> Bool {
  self.hit_side
}
