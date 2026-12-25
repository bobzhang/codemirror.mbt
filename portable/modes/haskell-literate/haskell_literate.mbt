// Bird-style literate Haskell from CodeMirror 5.

///|
struct State {
  haskell : @haskell.State
}

///|
/// Start a literate Haskell document. Haskell's lexical state persists across
/// intervening prose lines.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { haskell: @haskell.State::new(), }
}

///|
pub fn begins_code(line : String, pos : Int32) -> Bool {
  line.get(pos) == Some('>')
}

///|
/// Highlight a physical line using scalar-aligned UTF-16 spans. A leading
/// bird track is a meta token. Its suffix is scanned by the Haskell mode.
///
/// ```mbt check
/// test {
///   let s = @lhs.State::new()
///   assert_eq(s.tokenize_line(">data")[1].style, Some("keyword"))
///   assert_eq(s.tokenize_line("prose")[0].style, Some("comment"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    return []
  }
  if !begins_code(line, 0) {
    return [{ start: 0, end: line.length(), style: Some("comment"), }]
  }
  let spans : Array[@tokenizer.Span] = [
    { start: 0, end: 1, style: Some("meta"), },
  ]
  for token in self.haskell.tokenize_line(line[1:].to_owned()) {
    spans.push({
      start: token.start + 1,
      end: token.end + 1,
      style: token.style,
    })
  }
  spans
}

///|
/// Highlight a document, retaining line-relative offsets in the original text.
///
/// ```mbt check
/// test {
///   assert_eq(@lhs.tokenize("prose\r\n>😀")[1][1].end, 3)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
