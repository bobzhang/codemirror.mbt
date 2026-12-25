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
  line : Int32
  ch : Int32
  sticky : Sticky?
  x_rel : Double
  outside : Int32
  hit_side : Bool
}

///|
#alias(new, pending_deprecated="Use `Pos(...)` instead")
pub fn Pos::Pos(line : Int32, ch : Int32, sticky? : Sticky) -> Pos {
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
pub fn Pos::with_hit_side(self : Pos) -> Pos {
  { ..self, hit_side: true, }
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

///|
/// Clip a document position to columns `0..=length` of one line. Supply the
/// line's nonnegative UTF-16 length.
/// A position before the line lands at its start, and one after it lands at
/// its end. Valid positions keep their identity, affinity and measurements.
pub fn Pos::clip_to_line(self : Pos, line : Int32, length : Int32) -> Pos {
  if self.line != line {
    Pos::new(line, if self.line < line { 0 } else { length })
  } else if self.ch > length {
    Pos::new(line, length)
  } else if self.ch < 0 {
    Pos::new(line, 0)
  } else {
    self
  }
}

///|
/// Clip to a document stored as lines. An empty array represents a single
/// empty line at `first_line`.
pub fn Pos::clip(
  self : Pos,
  lines : ArrayView[String],
  first_line~ : Int32 = 0,
) -> Pos {
  if lines.is_empty() || self.line < first_line {
    return self.clip_to_line(first_line, 0)
  }
  let last = lines.length() - 1
  let index = self.line - first_line
  // A negative difference here means the distance exceeds Int.MAX_VALUE.
  let i = if index < 0 { last } else { index.min(last) }
  self.clip_to_line(first_line + i, lines[i].length())
}
