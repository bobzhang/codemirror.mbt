///|
pub fn slice_index(pos : Int32, len : Int32) -> Int32 {
  if pos < 0 {
    (len + pos).max(0)
  } else {
    pos.min(len)
  }
}

///|
/// End of a quoted token after its opener, or from a continuation cursor.
pub fn literal(line : String, pos : Int32, quote : UInt16) -> (Int32, Bool) {
  let mut escaped = false
  for i in pos.max(0)..<line.length() {
    let c = line[i]
    if c == quote && !escaped {
      return (i + 1, true)
    }
    escaped = !escaped && c == '\\'
  }
  (line.length().max(pos), false)
}

///|
/// IRI text after its opening angle bracket. Whitespace or '=' makes this
/// an operator instead, and the closing '>' is optional.
pub fn iri(line : String, pos : Int32) -> Int32? {
  if line.get(pos) is Some(c) && (@tokenizer.is_space(c) || c == '=') {
    return None
  }
  let end = @lexer.take_while(line, pos, c => {
    !@tokenizer.is_space(c) && c != '>'
  })
  Some(if line.get(end) == Some('>') { end + 1 } else { end })
}

///|
pub fn punctuation(c : UInt16) -> Bool {
  c is ('{' | '}' | '(' | ')' | '.' | ',' | ';' | '[' | ']')
}
