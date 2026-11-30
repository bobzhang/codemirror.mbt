// Port of mode/diff/diff.js.

///|
fn token_name(unit : UInt16?) -> String? {
  match unit {
    Some('+') => Some("positive")
    Some('-') => Some("negative")
    Some('@') => Some("meta")
    _ => None
  }
}

///|
/// Return the raw CodeMirror cursor and style. At a logical start inside the
/// line's trailing whitespace, trimming can move the cursor back before `pos`.
pub fn step_cursor(line : String, pos : Int32, sol~ : Bool) -> (Int32, String?) {
  let length = line.length()
  if sol {
    let mut end = length
    while end > 0 && (line[end - 1] == ' ' || line[end - 1] == '\t') {
      end -= 1
    }
    if end > 0 || length == 0 {
      return (end, token_name(line.get(pos)))
    }
  }
  let style = match token_name(line.get(0)) {
    Some(name) => "error " + name
    None => "error"
  }
  (length, Some(style))
}

///|
pub fn tokenize_line(line : String) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => step_cursor(line, pos, sol=pos == 0)).collect()
}

///|
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  @tokenizer.lines(text).map(tokenize_line).collect()
}
