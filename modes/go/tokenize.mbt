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

///|
/// ECMAScript WhiteSpace and LineTerminator, as matched by StringStream.eatSpace.
fn is_space(c : UInt16) -> Bool {
  match c {
    0x0009..<=0x000D
    | 0x0020
    | 0x00A0
    | 0x1680
    | 0x2000..<=0x200A
    | 0x2028
    | 0x2029
    | 0x202F
    | 0x205F
    | 0x3000
    | 0xFEFF => true
    _ => false
  }
}

///|
fn whitespace_end(text : String, start : Int32) -> Int32 {
  for i = start; i < text.length(); i = i + 1 {
    guard is_space(text[i]) else { break i }
  } nobreak {
    text.length()
  }
}

///|
/// Compute indentation for a full line before tokenizing it. None means that
/// CodeMirror would keep the current indentation inside a string or comment.
pub fn State::indent(self : State, line : String) -> Int32? {
  self.indent_after(
    line.clamped_view(start=whitespace_end(line, 0)),
    consume_case=false,
  )
}
