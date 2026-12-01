///|
/// `String.prototype.slice` in portable MoonBit: offsets are UTF-16 code
/// units, a negative offset counts from the end, offsets are clamped to the
/// string, and an empty range gives "". Like JavaScript, it may split a
/// surrogate pair: callers from JS can pass any offset.
fn js_slice(s : String, start : Int32, end : Int32) -> String {
  let len = s.length()
  let from = if start < 0 { (len + start).max(0) } else { start.min(len) }
  let to = if end < 0 { (len + end).max(0) } else { end.min(len) }
  if from >= to {
    ""
  } else {
    s.unsafe_view(start=from, end=to).to_owned()
  }
}

///|
/// `String.prototype.split` with a non-empty literal separator, in portable
/// MoonBit.
fn js_split(s : String, sep : String) -> Array[String] {
  s.split(sep).map(v => v.to_owned()).collect()
}

///|
/// Split at "\r\n", "\r" or "\n", keeping empty lines (including a final
/// one), like JavaScript's `s.split(/\r\n?|\n/)`.
pub fn split_lines_auto(s : String) -> Array[String] {
  let lines = []
  let mut start = 0
  let mut i = 0
  while i < s.length() {
    let c = s[i]
    if c == '\r' || c == '\n' {
      lines.push(js_slice(s, start, i))
      i += if c == '\r' && i + 1 < s.length() && s[i + 1] == '\n' {
        2
      } else {
        1
      }
      start = i
    } else {
      i += 1
    }
  }
  lines.push(js_slice(s, start, s.length()))
  lines
}
