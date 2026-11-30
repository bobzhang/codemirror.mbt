///|
/// Split at LF, CRLF or CR. Preserve empty lines, including the last one.
fn split_lines(text : String) -> Array[String] {
  let lines = []
  let mut start = 0
  for i = 0; i < text.length(); {
    match text[i] {
      '\r' | '\n' => {
        lines.push(text[start:i].to_owned())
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
  lines.push(text[start:].to_owned())
  lines
}
