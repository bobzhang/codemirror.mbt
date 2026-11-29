///|
priv enum Phase {
  Before
  Headers(String)
  HeaderValue(String)
  Body(String)
  After
}

///|
pub struct State {
  priv mut phase : Phase
}

///|
/// Start reading a new armored block.
pub fn State::new() -> State {
  { phase: Before, }
}

///|
/// Read the label between the opening marker and the final five dashes.
/// JavaScript's dot in the original mode excludes the four line terminators.
fn boundary_label(line : String, pos : Int32, prefix : String) -> String? {
  guard line.get(pos) == Some('-') && line[pos:].has_prefix(prefix) else {
    return None
  }
  let start = pos + prefix.length()
  let mut end = line.length()
  while end > start && @tokenizer.is_space(line[end - 1]) {
    end -= 1
  }
  guard end >= start + 5 && line[start:end].has_suffix("-----") else {
    return None
  }
  let label = line[start:end - 5]
  for c in label {
    if c is ('\r' | '\n' | '\u{2028}' | '\u{2029}') {
      return None
    }
  }
  Some(label.to_owned())
}

///|
fn State::blank(self : State) -> Unit {
  if self.phase is Headers(label) {
    self.phase = Body(label)
  }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let end = line.length()
  match self.phase {
    Before if sol && boundary_label(line, pos, "-----BEGIN ") is Some(label) => {
      self.phase = Headers(label)
      return (end, Some("tag"))
    }
    Headers(label) if sol => {
      let name_end = @lexer.take_while(line, pos, @lexer.ascii_word)
      if name_end > pos && line.get(name_end) == Some(':') {
        self.phase = HeaderValue(label)
        return (name_end + 1, Some("atom"))
      }
    }
    HeaderValue(label) => {
      self.phase = Headers(label)
      return (end, Some("string"))
    }
    Body(label) => {
      if sol && boundary_label(line, pos, "-----END ") is Some(closing) {
        if closing != label {
          return (end, Some("error"))
        }
        self.phase = After
        return (end, Some("tag"))
      }
      let next = @lexer.take_while(line, pos, c => {
        c is ('A'..<='Z' | 'a'..<='z' | '0'..<='9' | '+' | '/' | '=')
      })
      if next > pos {
        return (next, None)
      }
      return (
        if line.get(pos) is Some(c) {
          pos + width(c)
        } else {
          pos
        },
        Some("error"),
      )
    }
    _ => ()
  }
  if @tokenizer.whitespace_end(line, pos) < end {
    if self.phase is Headers(label) {
      self.phase = Body(label)
    }
    (end, Some("error"))
  } else {
    (end, None)
  }
}

///|
/// Highlight one line and carry the block phase into the following line.
///
/// ```mbt check
/// test {
///   let s = @asciiarmor.State::new()
///   assert_eq(s.tokenize_line("-----BEGIN KEY-----")[0].style, Some("tag"))
///   ignore(s.tokenize_line(""))
///   assert_eq(s.tokenize_line("YQ==")[0].style, None)
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    self.blank()
  }
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos == 0, @tokenizer.scalar_width)
  }).collect()
}

///|
/// Tokenize a document of ASCII-armored data into line-relative UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@asciiarmor.tokenize("x\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
