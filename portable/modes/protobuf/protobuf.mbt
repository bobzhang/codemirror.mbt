// Protocol Buffers (CodeMirror 5 mode/protobuf).

///|
let keyword_array : Array[String] = [
  "package", "message", "import", "syntax", "required", "optional", "repeated", "reserved",
  "default", "extensions", "packed", "bool", "bytes", "double", "enum", "float",
  "string", "int32", "int64", "uint32", "uint64", "sint32", "sint64", "fixed32",
  "fixed64", "sfixed32", "sfixed64", "option", "service", "rpc", "returns",
]

///|
let keywords : Set[String] = Set::from_iter(keyword_array.iter())

///|
pub fn read_code_unit(line : String, pos : Int32) -> (Int32, String?) {
  guard line.get(pos) is Some(c) else { return (pos, None) }
  let space_end = @tokenizer.whitespace_end(line, pos)
  if space_end > pos {
    return (space_end, None)
  }
  if c == '/' && line.get(pos + 1) == Some('/') {
    return (line.length(), Some("comment"))
  }
  if c is ('A'..<='Z' | 'a'..<='z' | '_') || c >= 0xA1 {
    let ascii_end = @lexer.take_while(line, pos, @lexer.ascii_word)
    // Upstream recognizes keywords at an ASCII word boundary even before
    // a non-ASCII identifier, as in "message名".
    if ascii_end > pos &&
      keywords.contains(
        line.clamped_view(start=pos, end=ascii_end).to_lower().to_owned(),
      ) {
      return (ascii_end, Some("keyword"))
    }
    let end = @lexer.take_while(line, ascii_end, u => {
      u >= 0xA1 || @lexer.ascii_word(u)
    })
    return (end, Some("variable"))
  }
  lexmatch line[pos:] with longest {
    (re"^[+\-]?0x[0-9A-Fa-f]+" as n, after=_) =>
      (pos + n.length(), Some("number"))
    (re"^[+\-]?([0-9]*[.][0-9]+|[0-9]+)([EeDd][+\-]?[0-9]+)?" as n, after=_) =>
      (pos + n.length(), Some("number"))
    (re"^\"([^\"]|\"\")*\"" as s, after=_) => (pos + s.length(), Some("string"))
    (re"^'([^']|'')*'" as s, after=_) => (pos + s.length(), Some("string"))
    _ => (pos + 1, None)
  }
}

///|
/// Tokenize a Protocol Buffers line into half-open UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@protobuf.tokenize_line("message")[0].style, Some("keyword"))
/// }
/// ```
pub fn tokenize_line(line : String) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => read_code_unit(line, pos)).collect()
}

///|
/// Tokenize a Protocol Buffers document, returning one span array per line.
///
/// ```mbt check
/// test {
///   assert_eq(@protobuf.tokenize("// comment\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  @tokenizer.lines(text).map(tokenize_line).collect()
}

///|
/// Return completion keywords in registration order.
pub fn hint_words() -> Iter[String] {
  keyword_array.iter()
}
