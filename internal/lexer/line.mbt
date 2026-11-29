///|
pub struct Input {
  line : String
  width : (UInt16) -> Int32
  lowercase_word : (Int32, Int32) -> String
}

///|
/// Read one unit (editor) or scalar (standalone). CodeMirror's next()
/// advances before the start of the buffer and stays still at end of line.
pub fn Input::next(self : Input, pos : Int32) -> (UInt16?, Int32) {
  match self.line.get(pos) {
    Some(c) => (Some(c), pos + (self.width)(c))
    None => (None, if pos < 0 { pos + 1 } else { pos })
  }
}

///|
pub fn tokenize_line(
  line : String,
  read : (Input, Int32) -> (Int32, String?),
) -> Array[@tokenizer.Span] {
  let input : Input = {
    line,
    width: @tokenizer.scalar_width,
    lowercase_word: (start, end) => {
      // These modes allow any first scalar followed by ASCII word characters.
      // U+212A is the only non-ASCII scalar JS lowercases to an ASCII letter.
      let word = line.clamped_view(start~, end~)
      match word {
        ['K', .. rest] => "k" + rest.to_owned().to_lower()
        _ => word.to_owned().to_lower()
      }
    },
  }
  @tokenizer.spans(line, pos => read(input, pos)).collect()
}

///|
pub fn ascii_word(c : UInt16) -> Bool {
  match c {
    'A'..<='Z' | 'a'..<='z' | '0'..<='9' | '_' => true
    _ => false
  }
}

///|
pub fn take_while(
  line : String,
  pos : Int32,
  accept : (UInt16) -> Bool,
) -> Int32 {
  let mut i = pos
  while line.get(i) is Some(c) && accept(c) {
    i += 1
  }
  i
}

///|
/// Read from just after the opener, or from a continuation line. The second
/// result indicates that an unescaped trailing backslash continues the string.
pub fn quoted_end(line : String, pos : Int32, quote : UInt16) -> (Int32, Bool) {
  let mut escaped = false
  for i in pos..<line.length() {
    let c = line[i]
    if c == quote && !escaped {
      return (i + 1, false)
    }
    escaped = !escaped && c == '\\'
  }
  (line.length(), escaped)
}
