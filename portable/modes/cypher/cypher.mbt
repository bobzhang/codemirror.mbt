///|
fn operator(c : UInt16) -> Bool {
  c is ('*' | '+' | '-' | '<' | '>' | '=' | '&' | '|' | '~' | '%' | '^')
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
fn read_nonspace(
  line : String,
  pos : Int32,
  token_start : Int32,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let c = line.get(pos)
  match c {
    Some('"' | '\'' as quote) => {
      // An unclosed quote is a one-unit string token.
      let next = pos + 1
      let end = match line[next:].find_code_unit(quote) {
        Some(i) => next + i + 1
        None => next
      }
      return (end, Some("string"))
    }
    Some('{' | '}' | '(' | ')' | ',' | '.' | ';' | '[' | ']') =>
      return (pos + 1, Some("node"))
    Some('/') if line.get(pos + 1) == Some('/') =>
      return (line.length(), Some("comment"))
    Some(c) if operator(c) =>
      return (@lexer.take_while(line, pos + 1, operator), None)
    _ => ()
  }
  let first_end = match c {
    Some(c) => pos + width(c)
    None if pos < line.length() => pos + 1
    None => pos
  }
  let end = if first_end >= 0 && first_end < line.length() {
    @lexer.take_while(line, first_end, @lexer.ascii_word)
  } else {
    first_end
  }
  if line.get(end) == Some(':') {
    return (
      @lexer.take_while(line, end + 1, u => u == '-' || @lexer.ascii_word(u)),
      Some("atom"),
    )
  }
  // current() can begin before a nested mode's cursor.
  let from = slice_index(line, token_start)
  let until = slice_index(line, end)
  if until > from &&
    until - from <= longest_word &&
    line[from] is ('A'..<='Z' | 'a'..<='z') &&
    @lexer.ascii_word(line[until - 1]) {
    let word = line[from:until].to_lower().to_owned()
    if word_styles.get(word) is Some(style) {
      return (end, Some(style))
    }
  }
  (end, Some("variable"))
}

///|
/// Highlight a Cypher query line. Token boundaries are UTF-16 offsets.
///
/// ```mbt check
/// test {
///   assert_eq(@cypher.tokenize_line("MATCH (n)")[0].style, Some("keyword"))
/// }
/// ```
pub fn tokenize_line(line : String) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    if @tokenizer.is_space(line[pos]) {
      (@tokenizer.whitespace_end(line, pos), None)
    } else {
      read_nonspace(line, pos, pos, @tokenizer.scalar_width)
    }
  }).collect()
}

///|
/// Return one array of spans per query line.
///
/// ```mbt check
/// test {
///   assert_eq(@cypher.tokenize("RETURN 1\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  @tokenizer.lines(text).map(tokenize_line).collect()
}

///|
/// Read one non-whitespace token at the supplied editor cursor.
pub fn read_token(
  line : String,
  pos : Int32,
  start : Int32,
) -> (Int32, String?) {
  read_nonspace(line, pos, start, _ => 1)
}
