///|
struct HxmlState {
  mut in_string : Bool
}

///|
/// Start a Haxe compiler options file.
#alias(new, pending_deprecated="Use `HxmlState(...)` instead")
pub fn HxmlState::HxmlState() -> HxmlState {
  { in_string: false, }
}

///|
fn HxmlState::read(self : HxmlState, s : Cursor, sol : Bool) -> String? {
  let c = s.line.get(s.pos)
  if c == Some('#') {
    s.pos = s.line.length()
    return Some("comment")
  }
  if sol && c == Some('-') {
    s.pos += 1
    let long = s.eat(c => c == '-')
    let is_define = s.eat(c => c == 'D')
    s.take(c => c is ('a'..<='z' | 'A'..<='Z'))
    return Some(
      if is_define {
        "keyword c"
      } else if long {
        "keyword a"
      } else {
        "variable-2"
      },
    )
  }
  if !self.in_string && c == Some('\'') {
    self.in_string = true
    s.pos += 1
  }
  if self.in_string {
    let start = s.pos.clamp(min=0, max=s.line.length())
    if s.line.unsafe_view(start~, end=s.line.length()).find_code_unit('\'')
      is Some(n) {
      s.pos = start + n + 1
      self.in_string = false
    } else {
      s.pos = s.line.length()
    }
    return Some("string")
  }
  if s.pos < s.line.length() {
    s.pos += 1
  }
  None
}

///|
/// Highlight a physical HXML line and keep its quote state for the next line.
pub fn HxmlState::tokenize_line(
  self : HxmlState,
  line : String,
) -> Array[@tokenizer.Span] {
  let c : Cursor = { line, pos: 0, start: 0, }
  @lexer.spans_from_code_units(line, pos => {
    c.start = pos
    c.pos = pos
    let k = self.read(c, pos == 0)
    (c.pos, k)
  })
}

///|
/// Tokenize a complete HXML options file.
pub fn tokenize_hxml(text : String) -> Array[Array[@tokenizer.Span]] {
  let state = HxmlState::new()
  @tokenizer.lines(text).map(line => state.tokenize_line(line)).collect()
}

///|
/// Copy the state of a compiler options file.
pub fn HxmlState::copy(self : HxmlState) -> HxmlState {
  { ..self, }
}

///|
/// Read one raw HXML token at the host cursor.
pub fn HxmlState::read_token(
  self : HxmlState,
  line : String,
  start : Int32,
  pos : Int32,
  sol~ : Bool,
) -> (Int32, String?) {
  let cursor : Cursor = { line, start, pos, }
  let style = self.read(cursor, sol)
  (cursor.pos, style)
}
