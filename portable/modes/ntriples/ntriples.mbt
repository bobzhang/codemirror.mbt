// N-Triples and N-Quads share the same token styles.

///|
fn through(line : String, start : Int32, delimiter : UInt16) -> Int32 {
  let end = @lexer.take_while(line, start, u => u != delimiter)
  if end < line.length() {
    end + 1
  } else {
    end
  }
}

///|
fn read_token(
  line : String,
  pos : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  guard line.get(pos) is Some(c) else { return (pos, None) }
  match c {
    '<' => {
      let end = @lexer.take_while(line, pos + 1, u => u != '#' && u != '>')
      (if line.get(end) == Some('>') { end + 1 } else { end }, Some("variable"))
    }
    '#' => {
      let end = @lexer.take_while(line, pos + 1, u => u != '>' && u != ' ')
      (end, Some("variable-2"))
    }
    '>' => (pos + 1, Some("variable"))
    '_' => (through(line, pos + 1, ' '), Some("builtin"))
    '"' => (through(line, pos + 1, '"'), Some("string"))
    '@' => (through(line, pos + 1, ' '), Some("string-2"))
    '^' => {
      // Upstream consumes the second marker before looking for the closing '>'.
      let after_marker = (pos + 2).min(line.length())
      (through(line, after_marker, '>'), Some("variable"))
    }
    _ => (pos + width(c), None)
  }
}

///|
/// Tokenize an N-Triples or N-Quads line into half-open UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@ntriples.tokenize_line("<s>")[0].style, Some("variable"))
/// }
/// ```
pub fn tokenize_line(line : String) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => read_token(line, pos, @tokenizer.scalar_width)).collect()
}

///|
/// Tokenize an N-Triples or N-Quads document, returning one span array per line.
///
/// ```mbt check
/// test {
///   assert_eq(@ntriples.tokenize("_:s\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  @tokenizer.lines(text).map(tokenize_line).collect()
}

///|
/// Advance one editor token using raw UTF-16 offsets.
pub fn read_code_unit(line : String, pos : Int32) -> (Int32, String?) {
  read_token(line, pos, _ => 1)
}
