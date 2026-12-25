///|
struct State {
  mut comment : Bool
  indent_stack : Array[Int32]
  indent_unit : Int32
}

///|
/// Start an NSIS document outside a block comment.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State(indent_unit~ : Int32 = 2) -> State {
  { comment: false, indent_stack: [], indent_unit, }
}

///|
fn line_break(c : UInt16) -> Bool {
  c is ('\n' | '\r' | 0x2028 | 0x2029)
}

///|
fn digits(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn number_end(line : String, start : Int32) -> Int32? {
  let signed = line[start] is ('+' | '-')
  let base = if signed { start + 1 } else { start }
  if line.get(base) == Some('0') {
    let accept = match line.get(base + 1) {
      Some('x') => Some(c => digits(c) || c == ',' || c is ('a'..<='f'))
      Some('o') if !signed => Some(c => c is ('0'..<='7'))
      Some('b') if !signed => Some(c => c is ('0' | '1' | ','))
      _ => None
    }
    if accept is Some(f) {
      let end = @lexer.take_while(line, base + 2, f)
      if end > base + 2 {
        return Some(end)
      }
    }
  }
  guard !signed else { return None }
  let end = @lexer.take_while(line, start + 1, digits)
  // The decimal rule contains an unescaped dot, which consumes one code unit.
  Some(
    if line.get(end) is Some(c) && !line_break(c) {
      @lexer.take_while(line, end + 1, digits)
    } else {
      end
    },
  )
}

///|
fn string_end(line : String, start : Int32, quote : UInt16) -> Int32 {
  let mut i = start
  while i < line.length() {
    match line[i] {
      c if c == quote => return i + 1
      '\\' => {
        guard line.get(i + 1) is Some(next) && !line_break(next) else {
          return i
        }
        i += 2
      }
      _ => i += 1
    }
  }
  i
}

///|
fn word_at(line : String, from : Int32, start : Int32) -> (Int32, Word)? {
  let mut node = vocabulary
  for i in start..<line.length() {
    let c = line[i]
    let key = if c is ('A'..<='Z') { c + 32 } else { c }
    guard node.next.get(key) is Some(child) else { return None }
    node = child
    if node.word is Some(word) &&
      (start == from || word is (Keyword | Open | Close | PreviewClose)) &&
      (c == '}' || !(line.get(i + 1) is Some(next) && @lexer.ascii_word(next))) {
      return Some((i + 1, word))
    }
  }
  None
}

///|
/// Read one editor token and return its end offset in UTF-16 code units.
pub fn State::read_token(
  self : State,
  line : String,
  pos : Int32,
  indentation : () -> Int32,
  after_space : (Int32) -> Int32,
) -> (Int32, String?) {
  let from = if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
  let delta = pos - from
  guard line.get(from) is Some(c) else {
    return if self.comment {
      (pos, Some("comment"))
    } else {
      (if pos < line.length() { pos + 1 } else { pos }, None)
    }
  }
  if self.comment {
    for i in from..<line.length() {
      if line_break(line[i]) {
        // Simple mode's .* matches zero at a line separator. Consume it so
        // runMode can continue through a well-formed line containing U+2028.
        return (delta + i.max(from + 1), Some("comment"))
      }
      if line[i] == '*' && line.get(i + 1) == Some('/') {
        self.comment = false
        return (delta + i + 2, Some("comment"))
      }
    }
    return (delta + line.length(), Some("comment"))
  }
  if c is ('0'..<='9' | '+' | '-') && number_end(line, from) is Some(end) {
    return (delta + end, Some("number"))
  }
  if c is ('"' | '\'' | '`') {
    return (delta + string_end(line, from + 1, c), Some("string"))
  }
  if word_at(line, from, after_space(from)) is Some((end, word)) {
    match word {
      Open | MacroOpen =>
        self.indent_stack.push(indentation() + self.indent_unit)
      Close | MacroClose | VariableClose => ignore(self.indent_stack.pop())
      _ => ()
    }
    let style = match word {
      Keyword | Open | Close | PreviewClose => "keyword"
      Atom => "atom"
      Builtin => "builtin"
      MacroOpen | MacroClose => "variable-2"
      VariableClose => "variable"
    }
    return (delta + end, Some(style))
  }
  match c {
    '#' | ';' =>
      (
        delta + @lexer.take_while(line, from + 1, c => !line_break(c)),
        Some("comment"),
      )
    '/' if line.get(from + 1) == Some('*') => {
      self.comment = true
      (pos + 2, Some("comment"))
    }
    '-' | '+' | '/' | '*' | '=' | '<' | '>' | '!' =>
      (
        delta +
        @lexer.take_while(line, from + 1, c => {
          c is ('-' | '+' | '/' | '*' | '=' | '<' | '>' | '!')
        }),
        Some("operator"),
      )
    '$' => {
      match line.get(from + 1) {
        Some(c) if @lexer.ascii_word(c) =>
          return (
            delta +
            @lexer.take_while(line, from + 2, c => {
              c == '.' || @lexer.ascii_word(c)
            }),
            Some("variable"),
          )
        Some('{' | '(' as open) => {
          let end = @lexer.take_while(line, from + 2, c => {
            @lexer.ascii_word(c) || c is ('!' | '.' | ':' | '-')
          })
          let (close, style) : (UInt16, String) = if open == '{' {
            ('}', "variable-2")
          } else {
            (')', "variable-3")
          }
          if end > from + 2 && line.get(end) == Some(close) {
            return (delta + end + 1, Some(style))
          }
        }
        _ => ()
      }
      (pos + 1, None)
    }
    _ => (pos + 1, None)
  }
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
  let mut next_word = @tokenizer.whitespace_end(line, 0)
  for n in 0..<next_word {
    indent += if line[n] == '\t' { size - indent % size } else { 1 }
  }
  @lexer.spans_from_code_units(line, pos => {
    self.read_token(line, pos, () => indent, from => {
      // Simple mode emits an unstyled whitespace unit at a time when the
      // following word is not a command. Reuse the end on this immutable line.
      if from >= next_word {
        next_word = @tokenizer.whitespace_end(line, from)
      }
      next_word
    })
  })
}

///|
/// Tokenize a complete NSIS document.
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let state = State::new()
  @tokenizer.lines(text)
  .map(line => state.tokenize_line(line, tab_size~))
  .collect()
}

///|
/// Predict indentation from the open blocks and consecutive closing words.
pub fn State::indent(self : State, text_after : String) -> Int32 {
  let mut depth = self.indent_stack.length()
  let mut from = 0
  while !self.comment && depth > 0 {
    guard word_at(text_after, from, @tokenizer.whitespace_end(text_after, from))
      is Some((end, Close | PreviewClose | MacroClose | VariableClose)) else {
      break
    }
    depth -= 1
    from = end
  }
  self.indent_stack.get(depth - 1).unwrap_or(0)
}

///|
pub fn State::copy(self : State) -> State {
  { ..self, indent_stack: self.indent_stack.copy(), }
}

///|
pub fn State::in_comment(self : State) -> Bool {
  self.comment
}

///|
pub fn State::indent_levels(self : State) -> Array[Int32] {
  self.indent_stack.copy()
}
