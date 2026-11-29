///|
/// Half-open UTF-16 code-unit offsets into the original line. Standalone
/// tokenizers return endpoints on Unicode scalar boundaries.
#derive(Eq, Debug)
pub(all) struct Span {
  start : Int32
  end : Int32
  style : String?
}

///|
fn splits_pair(line : String, boundary : Int32) -> Bool {
  boundary < line.length() &&
  line[boundary - 1].is_leading_surrogate() &&
  line[boundary].is_trailing_surrogate()
}

///|
/// Return the exclusive UTF-16 end of the character at an in-bounds offset.
/// An unpaired code unit supplied by a JS caller advances by one.
pub fn next_char_end(line : String, start : Int32) -> Int32 {
  let boundary = start + 1
  if splits_pair(line, boundary) {
    boundary + 1
  } else {
    boundary
  }
}

///|
/// Visit tokens in order. The mode returns an exclusive end offset and style
/// for the token at start. Every token must advance to a scalar boundary within the line.
pub fn spans(line : String, read : (Int32) -> (Int32, String?)) -> Iter[Span] {
  let mut pos = 0
  Iter(() => {
    guard pos < line.length() else { return None }
    let start = pos
    let (end, style) = read(start)
    guard start < end && end <= line.length() else {
      abort("invalid token end offset")
    }
    guard !splits_pair(line, end) else {
      abort("token end splits a UTF-16 surrogate pair")
    }
    pos = end
    Some({ start, end, style, })
  })
}

///|
/// Iterate over lines split by LF, CRLF or CR, including a final empty line.
pub fn lines(text : String) -> Iter[String] {
  let mut start = 0
  let mut done = false
  Iter(() => {
    guard !done else { return None }
    let mut end = start
    while end < text.length() && text[end] != '\n' && text[end] != '\r' {
      end += 1
    }
    let line = text.clamped_view(start~, end~).to_owned()
    done = end == text.length()
    if !done {
      start = end + 1
      if text[end] == '\r' && start < text.length() && text[start] == '\n' {
        start += 1
      }
    }
    Some(line)
  })
}
