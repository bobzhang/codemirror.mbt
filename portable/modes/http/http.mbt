///|
priv enum Phase {
  Start
  StatusCode
  StatusText
  Path
  Protocol
  Header
  Body
}

///|
struct State {
  mut phase : Phase
}

///|
/// Start an HTTP request or response.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { phase: Start, }
}

///|
fn version_end(line : String, pos : Int32) -> Int32? {
  guard line.get(pos) == Some('H') else { return None }
  lexmatch line[pos:] {
    (re"^HTTP/[0-9][.][0-9]" as version, after=_) =>
      Some(pos + version.length())
    _ => None
  }
}

///|
fn status_style(line : String, start : Int32, end : Int32) -> String {
  // Ignore leading zeroes before classifying the three significant digits.
  let first = @lexer.take_while(line, start, c => c == '0')
  if end - first != 3 {
    return "error"
  }
  match line[first] {
    '1' => "positive informational"
    '2' => "positive success"
    '3' => "positive redirect"
    '4' => "negative client-error"
    '5' => "negative server-error"
    _ => "error"
  }
}

///|
/// Read one token, preserving the host's logical start of line.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  let end = line.length()
  // StringStream.match applies regexps to slice(pos); character reads at a
  // negative cursor see no input. Nested editor streams can start there.
  let slice_start = if pos < 0 { (end + pos).max(0) } else { pos }
  let cursor_delta = pos - slice_start
  match self.phase {
    Body => return (end, None)
    Header => {
      if !sol || line.get(pos) is Some(' ' | '\t') {
        return (end, Some("string"))
      }
      let rest = line.clamped_view(start=slice_start)
      if rest.find_code_unit(':') is Some(colon) {
        let name = rest[:colon]
        if name.find_code_unit('\r') is None &&
          name.find_code_unit('\n') is None &&
          name.find_code_unit('\u{2028}') is None &&
          name.find_code_unit('\u{2029}') is None {
          return (rest.start_offset() + cursor_delta + colon + 1, Some("atom"))
        }
      }
      return (end, Some("error"))
    }
    _ => ()
  }
  if line.get(pos) is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  match self.phase {
    Start => {
      if version_end(line, slice_start) is Some(next) {
        self.phase = StatusCode
        return (next + cursor_delta, Some("keyword"))
      }
      let method_end = @lexer.take_while(line, slice_start, c => {
        c is ('A'..<='Z')
      })
      let next = method_end + cursor_delta
      if method_end > slice_start && line.get(next) is Some(' ' | '\t') {
        self.phase = Path
        return (next, Some("keyword"))
      }
    }
    StatusCode => {
      let digits = @lexer.take_while(line, slice_start, c => c is ('0'..<='9'))
      if digits > slice_start {
        self.phase = StatusText
        return (
          digits + cursor_delta,
          Some(status_style(line, slice_start, digits)),
        )
      }
    }
    StatusText => {
      self.phase = Header
      return (end, None)
    }
    Path => {
      self.phase = Protocol
      if pos < 0 {
        return (pos, Some("string-2"))
      }
      return (
        @lexer.take_while(line, pos, c => !@tokenizer.is_space(c)).max(pos),
        Some("string-2"),
      )
    }
    Protocol if version_end(line, slice_start) == Some(end) => {
      self.phase = Header
      return (end + cursor_delta, Some("keyword"))
    }
    _ => ()
  }
  self.phase = Header
  (end, Some("error"))
}

///|
/// Tokenize one HTTP line, keeping the message state for subsequent lines.
///
/// ```mbt check
/// test {
///   let s = @http.State::new()
///   assert_eq(s.tokenize_line("GET / HTTP/1.1")[2].style, Some("string-2"))
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  if line.is_empty() {
    self.blank_line()
  }
  @tokenizer.spans(line, pos => self.read_token(line, pos, pos == 0)).collect()
}

///|
/// Tokenize an HTTP message into line-relative UTF-16 spans.
///
/// ```mbt check
/// test {
///   assert_eq(@http.tokenize("HTTP/1.1 200 OK\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the current lexical state.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// An empty line separates the HTTP headers from the body.
pub fn State::blank_line(self : State) -> Unit {
  self.phase = Body
}
