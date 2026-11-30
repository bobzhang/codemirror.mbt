///|
/// A source of lines in document order. Pass each zero-based line index and
/// UTF-16 length to the predicate. Stop and return true at its first match.
pub(open) trait TextLines {
  fn any_line_length(Self, (Int32, Int32) -> Bool) -> Bool
}

///|
pub impl TextLines for Array[String] with fn any_line_length(self, visit) {
  for i, line in self {
    if visit(i, line.length()) {
      return true
    }
  }
  false
}

///|
/// Convert a UTF-16 offset to a document position. An offset inside a line
/// separator maps to the preceding line end. Out-of-bounds offsets are clipped.
/// An empty source represents one empty line. An empty separator defaults to LF.
pub fn[L : TextLines] pos_from_index(
  lines : L,
  index : Int32,
  first_line~ : Int32 = 0,
  line_separator~ : String = "\n",
) -> Pos {
  if index <= 0 {
    return Pos::new(first_line, 0)
  }
  let separator_length = line_separator.length().max(1)
  let mut last_line = 0
  let mut last_length = 0
  let mut remaining = index
  let found = lines.any_line_length((i, length) => {
    last_line = i
    last_length = length
    let past_end = remaining - length
    if past_end < separator_length {
      return true
    }
    remaining = past_end - separator_length
    false
  })
  let ch = if found { remaining.min(last_length) } else { last_length }
  Pos::new(first_line + last_line, ch)
}

///|
/// Convert a document position to a UTF-16 offset from the start of the first
/// line. Clip positions to the document and count separators between lines.
pub fn[L : TextLines] index_from_pos(
  lines : L,
  pos : Pos,
  first_line~ : Int32 = 0,
  line_separator~ : String = "\n",
) -> Int32 {
  if pos.line < first_line {
    return 0
  }
  let target = pos.line - first_line
  let mut index = 0
  let mut last_line = 0
  lines.any_line_length((i, length) => {
    last_line = i
    if i == target {
      index += pos.ch.clamp(min=0, max=length)
      return true
    }
    index += length
    false
  })
  |> ignore
  index + last_line * line_separator.length().max(1)
}
