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
/// `String.prototype.split` with a non-empty literal separator. While `core`
/// runs only on JavaScript this is the native call, which is about twice as
/// fast as the portable `split_portable`. When the document code moves out of
/// `core`, the JS build keeps this and other backends use `split_portable`.
fn js_split(s : String, sep : String) -> Array[String] {
  @js.str_split(s, sep)
}

///|
/// Portable `js_split`; tested against JavaScript's `split`.
fn split_portable(s : String, sep : String) -> Array[String] {
  s.split(sep).map(v => v.to_owned()).collect()
}

///|
/// Split at "\r\n", "\r" or "\n", keeping empty lines (including a final
/// one). While `core` runs only on JavaScript this is the regexp split, which
/// V8 runs far faster than a code-unit scan on long ASCII lines. When the
/// document code moves out of `core`, other backends use
/// `split_lines_portable`.
pub fn split_lines_auto(s : String) -> Array[String] {
  split_lines_re.split(s)
}

///|
let split_lines_re : @js.RegExp = @js.RegExp::new("\\r\\n?|\\n")

///|
/// Portable `split_lines_auto`; tested against the regexp split.
fn split_lines_portable(s : String) -> Array[String] {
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
