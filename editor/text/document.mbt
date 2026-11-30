///|
/// A standalone, zero-based line document. Columns count UTF-16 code units.
pub struct Document {
  priv lines : Array[String]
}

///|
pub fn Document::new(text : String) -> Document {
  { lines: split_lines(text), }
}

///|
pub fn Document::line_count(self : Document) -> Int32 {
  self.lines.length()
}

///|
pub fn Document::get_line(self : Document, line : Int32) -> String? {
  self.lines.get(line)
}

///|
pub fn Document::get_value(
  self : Document,
  line_sep~ : String = "\n",
) -> String {
  self.lines.join(line_sep)
}

///|
/// Text operations snap an offset inside a surrogate pair to the start of the
/// scalar so all returned strings remain well formed.
fn Document::boundary(self : Document, pos : @selection.Pos) -> @selection.Pos {
  let pos = pos.clip(self.lines)
  let line = self.lines[pos.line]
  if pos.ch > 0 &&
    pos.ch < line.length() &&
    line[pos.ch].is_trailing_surrogate() &&
    line[pos.ch - 1].is_leading_surrogate() {
    @selection.Pos::new(pos.line, pos.ch - 1)
  } else {
    pos
  }
}

///|
/// Read a half-open range. An empty or reversed range yields an empty string.
pub fn Document::get_range(
  self : Document,
  from : @selection.Pos,
  to : @selection.Pos,
  line_sep~ : String = "\n",
) -> String {
  let from = self.boundary(from)
  let to = self.boundary(to)
  if @selection.cmp(from, to) >= 0 {
    return ""
  }
  let lines = self.lines[from.line:to.line + 1].to_owned()
  @line_text.range_text(lines, from, to, (s, a, b) => s[a:b].to_owned()).join(
    line_sep,
  )
}
