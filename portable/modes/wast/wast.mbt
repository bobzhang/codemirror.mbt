///|
struct State {
  mut comment : Bool
  indent_stack : Array[Int32]
  indent_unit : Int32
  mut break_hint : Int32
}

///|
/// Start a WebAssembly text-format document outside a block comment.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  { comment: false, indent_stack: [], indent_unit, break_hint: -1, }
}

///|
fn line_break(c : UInt16) -> Bool {
  c is ('\n' | '\r' | 0x2028 | 0x2029)
}

///|
// A line comment only matches if its suffix reaches EOF without a line
// terminator. One previously witnessed terminator is enough to prove failure
// even after an editor replaces or shortens the line: validate that unit.
fn State::has_break_after(self : State, line : String, from : Int32) -> Bool {
  if from <= self.break_hint &&
    line.get(self.break_hint) is Some(c) &&
    line_break(c) {
    return true
  }
  let rest = line.unsafe_view(start=from, end=line.length())
  for c in [('\n' : UInt16), '\r', 0x2028, 0x2029] {
    if rest.rev_find_code_unit(c) is Some(i) {
      self.break_hint = from + i
      return true
    }
  }
  false
}

///|
fn hex(c : UInt16) -> Bool {
  c is ('0'..<='9' | 'a'..<='f' | 'A'..<='F')
}

///|
fn variable_unit(c : UInt16) -> Bool {
  @lexer.ascii_word(c) ||
  c
  is ('`'
  | '+'
  | '-'
  | '*'
  | '/'
  | '\\'
  | '^'
  | '~'
  | '='
  | '<'
  | '>'
  | '!'
  | '?'
  | '@'
  | '#'
  | '$'
  | '%'
  | '&'
  | '|'
  | ':'
  | '.')
}

///|
fn string_end(line : String, from : Int32) -> Int32? {
  for i = from; i < line.length(); {
    let c = line[i]
    if c == '"' {
      return Some(i + 1)
    }
    if c <= 0x1f || c == 0x7f {
      return None
    }
    if c == '\\' {
      if line.get(i + 1) is Some('n' | 't' | '\\' | '\'' | '"') {
        continue i + 2
      }
      if line.get(i + 1) is Some(h) &&
        hex(h) &&
        line.get(i + 2) is Some(l) &&
        hex(l) {
        continue i + 3
      }
      return None
    }
    continue i + 1
  } nobreak {
    None
  }
}

///|
/// Read a single token at the host cursor.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  indentation : () -> Int32,
) -> (Int32, String?) {
  // The upstream rules match a fresh JS slice at each callback.
  let from = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  let delta = pos - from
  let unit = line.get(from)
  if self.comment {
    let end = for i in from..<line.length() {
      let c = line[i]
      if line_break(c) {
        break i
      }
      if c == ';' && line.get(i + 1) == Some(')') {
        self.comment = false
        return (delta + i + 2, Some("comment"))
      }
    } nobreak {
      line.length()
    }
    // The upstream .* can match zero units at U+2028/U+2029 and stall runMode.
    let next = if end == from && pos < line.length() {
      pos + 1
    } else {
      delta + end
    }
    return (next, Some("comment"))
  }
  match unit {
    Some('(') if line.get(from + 1) == Some(';') => {
      self.comment = true
      return (pos + 2, Some("comment"))
    }
    Some('(') => {
      self.indent_stack.push(indentation() + self.indent_unit)
      return (pos + 1, None)
    }
    Some(')') => {
      ignore(self.indent_stack.pop())
      return (pos + 1, None)
    }
    Some(';') if line.get(from + 1) == Some(';') =>
      if !self.has_break_after(line, from + 2) {
        return (delta + line.length(), Some("comment"))
      }
    Some('$') => {
      let end = @lexer.take_while(line, from + 1, variable_unit)
      if end > from + 1 {
        return (delta + end, Some("variable-2"))
      }
    }
    Some('"') if string_end(line, from + 1) is Some(end) =>
      return (delta + end, Some("string"))
    Some('+' | '-' | '0'..<='9' | 'a'..<='z' as c) => {
      let input = line.unsafe_view(start=from, end=line.length())
      if c is ('+' | '-' | '0'..<='9' | 'i' | 'n') &&
        number.execute(input) is Some(m) {
        return (pos + m.content().length(), Some("number"))
      }
      if c is ('a'..<='z') {
        if opcode.execute(input) is Some(m) {
          return (pos + m.content().length(), Some("keyword"))
        }
        if value_type.execute(input) is Some(m) {
          return (pos + m.content().length(), Some("atom"))
        }
      }
    }
    _ => ()
  }
  (if pos < line.length() { pos + 1 } else { pos }, None)
}

///|
/// Read a line with scalar-aligned, line-relative UTF-16 offsets.
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let size = if tab_size == 0 { 8 } else { tab_size }
  let mut indent = 0
  for n in 0..<@tokenizer.whitespace_end(line, 0) {
    indent += if line[n] == '\t' { size - indent % size } else { 1 }
  }
  @lexer.spans_from_code_units(line, pos => {
    self.read_token(line, pos, () => indent)
  })
}

///|
/// Tokenize a complete WebAssembly text-format document.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(line => s.tokenize_line(line, tab_size~)).collect()
}

///|
/// Return the editor indentation, or None in a block comment.
pub fn State::indent(self : State, text_after : String) -> Int32? {
  if self.comment {
    return None
  }
  let close = @lexer.take_while(text_after, 0, c => c == ')')
  Some(
    self.indent_stack.get(self.indent_stack.length() - 1 - close).unwrap_or(0),
  )
}
