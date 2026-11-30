///|
/// A token's start (inclusive) and end (exclusive) are UTF-16 offsets in its line.
#derive(Eq, Debug)
pub(all) struct Token {
  start : Int32
  end : Int32
  text : String
  style : String?
}

///|
/// Tokenize one line without its line terminator. Reuse the state on successive
/// lines to continue comments, raw strings and indentation contexts.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[Token] {
  self
  .line_spans(line, tab_size)
  .map(span => Token::{
    start: span.start,
    end: span.end,
    text: line.clamped_view(start=span.start, end=span.end).to_owned(),
    style: span.style,
  })
  .collect()
}

///|
fn State::line_spans(
  self : State,
  line : String,
  tab_size : Int32,
) -> Iter[@tokenizer.Span] {
  let source = @tokenizer.Line::new(line, tab_size~)
  @tokenizer.spans(line, pos => {
    self.read_token(
      line,
      pos,
      pos,
      sol=pos == 0,
      indentation=() => source.indentation(),
      column=() => source.column(pos),
    )
  })
}

///|
/// Tokenize a whole document, returning one token array per line, including
/// blank lines and the final empty line after a trailing line terminator.
/// LF, CRLF and CR are recognized; offsets are relative to each line.
pub fn tokenize(text : String, tab_size~ : Int32 = 8) -> Array[Array[Token]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Highlight a document as per-line spans without copying the token text.
///
/// ```mbt check
/// test {
///   let lines = @go.tokenize_spans("go fn()")
///   assert_eq(lines[0][0], { start: 0, end: 2, style: Some("keyword"), })
/// }
/// ```
pub fn tokenize_spans(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.line_spans(line, tab_size).collect())
  .collect()
}

///|
/// Preview indentation for a full line without advancing the state. None means that
/// CodeMirror would keep the current indentation inside a string or comment.
pub fn State::indent(self : State, line : String) -> Int32? {
  self.indent_after(line.clamped_view(start=@tokenizer.whitespace_end(line, 0)))
}
