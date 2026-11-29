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
  let stream = StringStream::new(line, tab_size~)
  @tokenizer.spans(line, start => {
    stream.start = start
    let style = self.read_token(stream)
    (stream.pos, style)
  })
  .map(span => Token::{
    start: span.start,
    end: span.end,
    text: line.clamped_view(start=span.start, end=span.end).to_owned(),
    style: span.style,
  })
  .collect()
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
/// Preview indentation for a full line without advancing the state. None means that
/// CodeMirror would keep the current indentation inside a string or comment.
pub fn State::indent(self : State, line : String) -> Int32? {
  self
  .indent_after(line.clamped_view(start=@tokenizer.whitespace_end(line, 0)))
  .columns()
}
