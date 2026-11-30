///|
/// Copy the current parser state.
pub fn State::copy(self : State) -> State {
  { ..self, stack: self.stack.copy(), lib_blocks: self.lib_blocks.copy(), }
}

///|
fn dedent(text : String) -> Bool {
  let mut a = @tokenizer.whitespace_end(text, 0)
  let mut b = text.length()
  if text.get(a) == Some('{') && text.get(a + 1) == Some('%') {
    a = @tokenizer.whitespace_end(text, a + 2)
  }
  while b > a && @tokenizer.is_space(text[b - 1]) {
    b -= 1
  }
  if b >= a + 2 && text[b - 2] == '%' && text[b - 1] == '}' {
    b -= 2
    while b > a && @tokenizer.is_space(text[b - 1]) {
      b -= 1
    }
  }
  if b - a == 1 && text[a] is (')' | '}' | ']') {
    return true
  }
  let mut end = a
  while end < b && @lexer.ascii_word(text[end]) {
    end += 1
  }
  if end == a {
    false
  } else {
    text[a:end] is ("end" | "else" | "elsif" | "rescue" | "ensure")
  }
}

///|
/// Indentation in columns for the upcoming line.
pub fn State::indent(self : State, text_after : String, unit~ : Int32) -> Int32 {
  unit * (self.current_indent - (if dedent(text_after) { 1 } else { 0 }))
}

///|
/// Read a raw token with the host's logical beginning of line.
pub fn State::read_raw(
  self : State,
  line : String,
  start : Int32,
  pos : Int32,
  line_start~ : Int32,
) -> (Int32, String?) {
  let s : Cursor = { line, start, pos, line_start, }
  let style = self.read(s)
  (s.pos, style)
}
