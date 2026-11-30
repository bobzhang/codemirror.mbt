// Positions.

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
fn clip_line(doc : Doc, n : Int32) -> Int32 {
  imax(doc.first, imin(n, doc.first + doc.size() - 1))
}

///|
/// Clip a position so that it exists within the document.
pub fn clip_pos(doc : Doc, pos : Pos) -> Pos {
  if pos.line < doc.first {
    return Pos::new(doc.first, 0)
  }
  let last = doc.first + doc.size() - 1
  if pos.line > last {
    return Pos::new(last, get_line(doc, last).text.length())
  }
  clip_to_len(pos, get_line(doc, pos.line).text.length())
}

///|
fn clip_to_len(pos : Pos, linelen : Int32) -> Pos {
  let ch = pos.ch
  if ch > linelen {
    Pos::new(pos.line, linelen)
  } else if ch < 0 {
    Pos::new(pos.line, 0)
  } else {
    pos
  }
}

///|
/// Position at the end of a line (`Pos(line)` with no ch in JS).
pub fn line_end_pos(doc : Doc, line : Int32) -> Pos {
  clip_pos(doc, Pos::new(line, 1 << 30))
}

///|
fn clip_pos_array(doc : Doc, array : Array[Pos]) -> Array[Pos] {
  array.map(p => clip_pos(doc, p))
}
