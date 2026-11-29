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
  let tokens = []
  while !stream.eol() {
    let style = self.read_token(stream)
    tokens.push({
      start: stream.start,
      end: stream.pos,
      text: stream.current(),
      style,
    })
    stream.start = stream.pos
  }
  tokens
}

///|
/// Tokenize a whole document, returning one token array per line, including
/// blank lines and the final empty line after a trailing line terminator.
/// LF, CRLF and CR are recognized; offsets are relative to each line.
pub fn tokenize(text : String, tab_size~ : Int32 = 8) -> Array[Array[Token]] {
  let state = State::new()
  let lines = []
  let mut start = 0
  let mut i = 0
  while i < text.length() {
    let c = text[i]
    if c == '\r' || c == '\n' {
      lines.push(
        state.tokenize_line(
          text.clamped_view(start~, end=i).to_owned(),
          tab_size~,
        ),
      )
      if c == '\r' && i + 1 < text.length() && text[i + 1] == '\n' {
        i += 1
      }
      start = i + 1
    }
    i += 1
  }
  lines.push(
    state.tokenize_line(text.clamped_view(start~).to_owned(), tab_size~),
  )
  lines
}
