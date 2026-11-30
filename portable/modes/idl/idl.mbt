// IDL (Interactive Data Language).

///|
let word_styles : Map[String, String] = {
  let styles = Map([])
  for word in builtin_array {
    styles[word] = "builtin"
  }
  for word in keyword_array {
    styles[word] = "keyword"
  }
  for
    word in [
      "and", "or", "xor", "not", "mod", "eq", "ne", "lt", "le", "gt", "ge",
    ] {
    styles[word] = "operator"
  }
  styles
}

///|
fn non_ascii_name_unit(c : UInt16) -> Bool {
  c >= 0xA1 && !@tokenizer.is_space(c)
}

///|
/// Read a single token at a nonnegative UTF-16 offset.
pub fn read_token(line : String, pos : Int32) -> (Int32, String?) {
  let end = @tokenizer.whitespace_end(line, pos)
  if end > pos || pos >= line.length() {
    return (end, None)
  }
  let c = line[pos]
  if c == ';' {
    return (line.length(), Some("comment"))
  }
  if c is ('a'..<='z' | 'A'..<='Z' | '_') || c >= 0xA1 {
    let end = @lexer.take_while(line, pos, @lexer.ascii_word)
    if line.get(end) is Some(u) && non_ascii_name_unit(u) {
      // Only ASCII names occur in the vocabulary. Consume the whole identifier
      // using source offsets even if a JS delimiter split its first scalar.
      let close = @lexer.take_while(line, end + 1, u => {
        @lexer.ascii_word(u) || non_ascii_name_unit(u)
      })
      return (close, Some("variable"))
    }
    let word = line.clamped_view(start=pos, end~).to_lower().to_owned()
    return (end, Some(word_styles.get(word).unwrap_or("variable")))
  }
  lexmatch line.clamped_view(start=pos) with longest {
    (re"^[+\-]?0x[0-9A-Fa-f]+" as n, after=_) =>
      (pos + n.length(), Some("number"))
    (re"^[+\-]?([0-9]*[.][0-9]+|[0-9]+)([EeDd][+\-]?[0-9]+)?" as n, after=_) =>
      (pos + n.length(), Some("number"))
    (re"^\"([^\"]|\"\")*\"" as s, after=_) => (pos + s.length(), Some("string"))
    (re"^'([^']|'')*'" as s, after=_) => (pos + s.length(), Some("string"))
    (re"^[+\-*&=<>/@#~$]", after=_) => (pos + 1, Some("operator"))
    _ => (pos + 1, None)
  }
}

///|
/// Tokenize one IDL line into half-open UTF-16 spans.
pub fn tokenize_line(line : String) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => read_token(line, pos)).collect()
}

///|
/// Tokenize an IDL document, returning one span array per line.
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  @tokenizer.lines(text).map(tokenize_line).collect()
}

///|
/// Builtins and keywords in their completion order.
pub fn hint_words() -> Iter[String] {
  builtin_array.iter().concat(keyword_array.iter())
}
