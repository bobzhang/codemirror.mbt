///|
priv enum Phase {
  Before
  Headers(String)
  HeaderValue(String)
  Body(String)
  After
}

///|
struct State {
  mut phase : Phase
}

///|
/// Start reading a new armored block.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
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
/// Apply the blank-line transition at the end of a header section.
pub fn State::blank(self : State) -> Unit {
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
  // CodeMirror matches regexps on slice(pos), but reads body characters with
  // charAt(pos). An embedded stream can have a cursor before its buffer.
  let slice_start = if pos < 0 { (end + pos).max(0) } else { pos }
  match self.phase {
    Before if sol &&
      boundary_label(line, slice_start, "-----BEGIN ") is Some(label) => {
      self.phase = Headers(label)
      return (pos + (end - slice_start), Some("tag"))
    }
    Headers(label) if sol => {
      let name_end = @lexer.take_while(line, slice_start, @lexer.ascii_word)
      if name_end > slice_start && line.get(name_end) == Some(':') {
        self.phase = HeaderValue(label)
        return (pos + (name_end - slice_start) + 1, Some("atom"))
      }
    }
    HeaderValue(label) => {
      self.phase = Headers(label)
      return (end, Some("string"))
    }
    Body(label) => {
      if sol && boundary_label(line, slice_start, "-----END ") is Some(closing) {
        let next = pos + (end - slice_start)
        if closing != label {
          return (next, Some("error"))
        }
        self.phase = After
        return (next, Some("tag"))
      }
      if pos < 0 {
        return (pos + 1, Some("error"))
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
  if @tokenizer.whitespace_end(line, slice_start) < end {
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

///|
/// Copy the lexical state at the current token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one editor token. The host supplies its virtual start-of-line flag.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  sol~ : Bool,
) -> (Int32, String?) {
  self.read_token(line, pos, sol, _ => 1)
}
