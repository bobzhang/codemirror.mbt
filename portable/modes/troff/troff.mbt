// troff mode (port of mode/troff/troff.js).

///|
fn word_end(line : String, start : Int32) -> Int32 {
  @lexer.take_while(line, start, u => @lexer.ascii_word(u) || u == '-')
}

///|
fn escape_end(line : String, start : Int32) -> Int32 {
  match line[start:] {
    ['f', 'B' | 'R' | 'I', ..] => start + 2
    ['u' | 'd' | '%' | '&', ..] => start + 1
    ['m', '[', .. name] =>
      match name.find_code_unit(']') {
        Some(i) => start + 2 + i + 1
        None => line.length()
      }
    ['s', '+' | '-', ..] =>
      @lexer.take_while(line, start + 2, u => u is ('0'..<='9' | '-'))
    ['(', ..] => word_end(line, start + 1)
    ['*', '(', ..] => word_end(line, start + 2)
    _ => start
  }
}

///|
fn read_token(
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  if pos < 0 {
    // StringStream.next consumes an empty code unit before the line. Its
    // following eatWhile can see the first word when the cursor reaches zero.
    let next = pos + 1
    return (if next == 0 { word_end(line, 0) } else { next }, None)
  }
  if pos >= line.length() {
    return (pos, None)
  }
  let end = @tokenizer.whitespace_end(line, pos)
  if end > pos {
    return (end, None)
  }
  let c = line[pos]
  if c == '\\' {
    return (escape_end(line, pos + 1), Some("string"))
  }
  if sol && (c == '.' || c == '\'') {
    let mut name = pos + 1
    if line.get(name) == Some('\\') {
      name += 1
      if line.get(name) == Some('"') {
        return (line.length(), Some("comment"))
      }
    }
    if c == '.' {
      lexmatch line[name:] {
        (re"^(TH|SH|SS|HP) ", after=_) => return (line.length(), Some("quote"))
        // Upstream tries a capital pair first, then a lowercase pair from
        // the cursor reached by that attempt.
        (re"^([BIR] |[A-Z]{2}|[A-Z]?[a-z]{2})" as request, after=_) =>
          return (name + request.length(), Some("attribute"))
        _ => ()
      }
    }
    return (word_end(line, name), None)
  }
  (word_end(line, pos + width(c)), None)
}

///|
/// Tokenize a troff line into half-open UTF-16 spans on Unicode scalar boundaries.
///
/// ```mbt check
/// test {
///   assert_eq(@troff.tokenize_line(".PP")[0].style, Some("attribute"))
/// }
/// ```
pub fn tokenize_line(line : String) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    read_token(line, pos, pos == 0, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Tokenize a troff document, returning one span array per source line.
///
/// ```mbt check
/// test {
///   assert_eq(@troff.tokenize(".PP\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  @tokenizer.lines(text).map(tokenize_line).collect()
}

///|
/// Advance one raw token, recognizing the virtual start of the line.
pub fn read_code_unit(
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  read_token(line, pos, sol, _ => 1)
}
