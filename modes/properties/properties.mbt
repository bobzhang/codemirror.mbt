// Properties / INI mode (port of mode/properties/properties.js).

///|
pub struct State {
  priv mut position : String
  priv mut next_multiline : Bool
  priv mut after_section : Bool
}

///|
pub fn State::new() -> State {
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
    self.read_token(line, pos, pos == 0, unit => {
      if unit.is_leading_surrogate() {
        2
      } else {
        1
      }
    })
  }).collect()
}

///|
pub fn tokenize(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}
