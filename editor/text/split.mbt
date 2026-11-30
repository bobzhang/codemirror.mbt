///|
/// Split at LF, CRLF or CR. Preserve empty lines, including the last one.
fn split_lines(
  text : String,
  slice~ : (String, Int32, Int32) -> String = slice_text,
) -> Array[String] {
  let lines = []
  let mut start = 0
  for i = 0; i < text.length(); {
    match text[i] {
      '\r' | '\n' => {
        lines.push(slice(text, start, i))
        start = if text[i] == '\r' &&
          i + 1 < text.length() &&
          text[i + 1] == '\n' {
          i + 2
        } else {
          i + 1
        }
        continue start
      }
      _ => continue i + 1
    }
  }
  lines.push(slice(text, start, text.length()))
  lines
}

///|
fn slice_text(line : String, start : Int32, end : Int32) -> String {
  line[start:end].to_owned()
}
