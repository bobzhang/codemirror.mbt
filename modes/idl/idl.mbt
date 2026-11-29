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
fn read_token(line : String, pos : Int32) -> (Int32, String?) {
  let end = @tokenizer.whitespace_end(line, pos)
  if end > pos || pos >= line.length() {
    return (end, None)
  }
  if line[pos] == ';' {
    return (line.length(), Some("comment"))
  }
  lexmatch line.clamped_view(start=pos) with longest {
    (re"^[+\-]?0x[0-9A-Fa-f]+" as n, after=_) =>
      (pos + n.length(), Some("number"))
    (re"^[+\-]?([0-9]*[.][0-9]+|[0-9]+)([EeDd][+\-]?[0-9]+)?" as n, after=_) =>
      (pos + n.length(), Some("number"))
    (re"^\"([^\"]|\"\")*\"" as s, after=_) => (pos + s.length(), Some("string"))
    (re"^'([^']|'')*'" as s, after=_) => (pos + s.length(), Some("string"))
    (
      re"^[_a-zA-Z\u{a1}-\u{10ffff}][_a-zA-Z0-9\u{a1}-\u{10ffff}]*" as w,
      after=_,
    ) =>
      (
        pos + w.length(),
        Some(word_styles.get(w.to_lower().to_owned()).unwrap_or("variable")),
      )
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
