///|
/// Trim an owned array of consecutive lines starting at from.line. A browser
/// slice can return a lone UTF-16 code unit at a JS caller's explicit offset.
pub fn range_text(
  lines : Array[String],
  from : @selection.Pos,
  to : @selection.Pos,
  slice : (String, Int32, Int32) -> String,
) -> Array[String] {
  if !lines.is_empty() {
    // A negative JS start is relative to the already trimmed prefix.
    if from.line == to.line && from.ch >= 0 {
      let line = lines[0]
      if from.ch != 0 || to.ch != line.length() {
        lines[0] = slice(line, from.ch, to.ch)
      }
      return lines
    }
    let last = lines.length() - 1
    if last == to.line - from.line {
      let line = lines[last]
      if to.ch != line.length() {
        lines[last] = slice(line, 0, to.ch)
      }
    }
    if from.ch != 0 {
      lines[0] = slice(lines[0], from.ch, lines[0].length())
    }
  }
  lines
}

///|
/// Compose the boundary lines of a replacement with the unchanged prefix and
/// suffix. A single output line is both the first and last line.
pub fn replacement_edges(
  first : String,
  from_ch : Int32,
  last : String,
  to_ch : Int32,
  inserted : ArrayView[String],
  slice : (String, Int32, Int32) -> String,
) -> (String, String) {
  let head = slice(first, 0, from_ch) + inserted[0]
  let suffix = slice(last, to_ch, last.length())
  if inserted.length() == 1 {
    let line = head + suffix
    (line, line)
  } else {
    (head, inserted[inserted.length() - 1] + suffix)
  }
}
