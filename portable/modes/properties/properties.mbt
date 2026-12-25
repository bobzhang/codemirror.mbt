// Properties / INI mode (port of mode/properties/properties.js).

///|
/// Fork the scanner at its current token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}

///|
/// Read one token using the editor's UTF-16 code-unit cursor.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  sol~ : Bool,
) -> (Int32, String?) {
  self.read_token(line, pos, sol, _ => 1)
}

///|
/// The current part of a properties entry, as reported by the editor.
pub fn State::position(self : State) -> String {
  self.position
}

///|
struct State {
  mut position : String
  mut next_multiline : Bool
  mut after_section : Bool
}

///|
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { position: "def", next_multiline: false, after_section: false, }
}

///|
fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  sol : Bool,
  width : (UInt16) -> Int32,
) -> (Int32, String?) {
  let sol = sol || self.after_section
  self.after_section = false
  if sol {
    if self.next_multiline {
      self.next_multiline = false
    } else {
      self.position = "def"
    }
  }
  if pos == line.length() && !self.next_multiline {
    self.position = "def"
  }
  let start = if sol { @tokenizer.whitespace_end(line, pos) } else { pos }
  guard line.get(start) is Some(ch) else { return (start, Some(self.position)) }
  let end = start + width(ch)
  match ch {
    '#' | '!' | ';' if sol => {
      self.position = "comment"
      (line.length(), Some("comment"))
    }
    '[' if sol => {
      self.after_section = true
      // Upstream skipTo leaves the cursor after '[' if no closing ']' exists.
      let suffix = line.clamped_view(start=end)
      let header_end = match suffix.find_code_unit(']') {
        Some(n) => end + n + 1
        None => end
      }
      (header_end, Some("header"))
    }
    '=' | ':' => {
      self.position = "quote"
      (end, None)
    }
    _ => {
      if ch == '\\' && self.position == "quote" && end == line.length() {
        self.next_multiline = true
      }
      (end, Some(self.position))
    }
  }
}

///|
/// Tokenize a line at Unicode scalar boundaries with UTF-16 offsets.
pub fn State::tokenize_line(
  self : State,
  line : String,
) -> Array[@tokenizer.Span] {
  @tokenizer.spans(line, pos => {
    self.read_token(line, pos, pos == 0, @tokenizer.scalar_width)
  }).collect()
}

///|
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
