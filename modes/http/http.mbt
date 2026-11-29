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
pub struct State {
  priv mut phase : Phase
}

///|
/// Start an HTTP request or response.
pub fn State::new() -> State {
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
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
) -> (Int32, String?) {
  let end = line.length()
  match self.phase {
    Body => return (end, None)
    Header => {
      if !sol || line.get(pos) is Some(' ' | '\t') {
        return (end, Some("string"))
      }
      let rest = line.clamped_view(start=pos)
      if rest.find_code_unit(':') is Some(colon) {
        let name = rest[:colon]
        if name.find_code_unit('\r') is None &&
          name.find_code_unit('\n') is None &&
          name.find_code_unit('\u{2028}') is None &&
          name.find_code_unit('\u{2029}') is None {
          return (rest.start_offset() + colon + 1, Some("atom"))
        }
      }
      return (end, Some("error"))
    }
    _ => ()
  }
  let space = @tokenizer.whitespace_end(line, pos)
  if space > pos {
    return (space, None)
  }
  match self.phase {
    Start => {
      if version_end(line, pos) is Some(next) {
        self.phase = StatusCode
        return (next, Some("keyword"))
      }
      let method_end = @lexer.take_while(line, pos, c => c is ('A'..<='Z'))
      if method_end > pos && line.get(method_end) is Some(' ' | '\t') {
        self.phase = Path
        return (method_end, Some("keyword"))
      }
    }
    StatusCode => {
      let digits = @lexer.take_while(line, pos, c => c is ('0'..<='9'))
      if digits > pos {
        self.phase = StatusText
        return (digits, Some(status_style(line, pos, digits)))
      }
    }
    StatusText => {
      self.phase = Header
      return (end, None)
    }
    Path => {
      self.phase = Protocol
      return (
        @lexer.take_while(line, pos, c => !@tokenizer.is_space(c)).max(pos),
        Some("string-2"),
      )
    }
    Protocol if version_end(line, pos) == Some(end) => {
      self.phase = Header
      return (end, Some("keyword"))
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
    self.phase = Body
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
