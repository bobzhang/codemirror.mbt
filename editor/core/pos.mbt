///|
pub using @selection {
  type Pos,
  type Sticky,
  cmp,
  equal_cursor_pos,
  copy_pos,
  max_pos,
  min_pos,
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
  let line = pos.line.min(doc.last_line())
  // Column zero is valid even on an empty line.
  if pos.line == line && pos.ch == 0 {
    return pos
  }
  pos.clip_to_line(line, get_line(doc, line).text.length())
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
