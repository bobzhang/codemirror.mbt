///|
let word_styles : Map[String, String] = {
  let table = Map([])
  for
    (list, style) in [
      (
        "TRUE FALSE ZEROES ZEROS ZERO SPACES SPACE LOW-VALUE LOW-VALUES ", "atom",
      ),
      ("- * ** / + < <= = > >= ", "builtin"),
      (keywords_str, "keyword"),
    ] {
    for word in list.split(" ") {
      table[word.to_owned()] = style
    }
  }
  table
}

///|
/// Each source scalar contributes at least one code unit to its uppercase
/// spelling and occupies at most two UTF-16 units before conversion.
let longest_source_word : Int32 = word_styles
  .keys()
  .fold(init=0, (n, word) => n.max(word.length() * 2))

///|
struct State {
  mut in_string : Bool
}

///|
/// Begin a fixed-format COBOL source file.
#alias(new, pending_deprecated="Use `State(...)` instead")
pub fn State::State() -> State {
  { in_string: false, }
}

///|
fn symbol(c : UInt16) -> Bool {
  @lexer.ascii_word(c) || c is ('*' | '+' | '-')
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn number_end(line : String, pos : Int32, c : UInt16) -> Int32? {
  let next = pos + 1
  if c == '0' && line.get(next) is Some('x' | 'X') {
    return Some(
      @lexer.take_while(line, next + 1, c => {
        digit(c) || c is ('A'..<='F' | 'a'..<='f')
      }),
    )
  }
  if !digit(c) && !(c is ('+' | '-') && line.get(next) is Some('0'..<='9')) {
    return None
  }
  let mut end = @lexer.take_while(line, next, digit)
  if line.get(end) == Some('.') {
    end = @lexer.take_while(line, end + 1, digit)
  }
  if line.get(end) is Some('e' | 'E') {
    end += 1
    if line.get(end) is Some('+' | '-') {
      end += 1
    }
    end = @lexer.take_while(line, end, digit)
  }
  Some(end)
}

///|
fn slice_index(line : String, pos : Int32) -> Int32 {
  if pos < 0 {
    (line.length() + pos).max(0)
  } else {
    pos.min(line.length())
  }
}

///|
/// Read a fixed-format token using the host's token start and visual column.
pub fn State::read_code_unit(
  self : State,
  line : String,
  pos : Int32,
  start : Int32,
  column : () -> Int32,
) -> (Int32, String?) {
  let ch = line.get(pos)
  if ch is Some(c) && @tokenizer.is_space(c) {
    return (@tokenizer.whitespace_end(line, pos), None)
  }
  if self.in_string {
    for i in pos.max(0)..<line.length() {
      if line[i] is ('"' | '\'') && !(line.get(i + 1) is Some('"' | '\'')) {
        self.in_string = false
        return (i + 1, Some("string"))
      }
    }
    return (line.length().max(pos), Some("string"))
  }
  let next = match ch {
    Some(_) => pos + 1
    None if pos < line.length() => pos + 1
    None => pos
  }
  let mut col = column()
  if col >= 0 && col <= 5 {
    return (next, Some("def"))
  }
  if col >= 72 && col <= 79 {
    return (line.length(), Some("header"))
  }
  match ch {
    Some('*') if col == 6 => return (line.length(), Some("comment"))
    Some('"' | '\'') => {
      self.in_string = true
      return (next, Some("string"))
    }
    Some('.') => return (next, Some("link"))
    Some(c) if number_end(line, pos, c) is Some(end) =>
      return (end, Some("number"))
    _ => ()
  }
  let from = slice_index(line, start)
  let mut end = next
  if col < 71 && line.get(next) is Some(c) && symbol(c) {
    let first_end = slice_index(line, next)
    for i in from..<first_end {
      if symbol(line[i]) {
        while col < 71 && line.get(end) is Some(c) && symbol(c) {
          col += 1
          end += 1
        }
        break
      }
    }
  }
  let until = slice_index(line, end).max(from)
  let style = if until - from > longest_source_word {
    None
  } else {
    word_styles.get(
      @case_mapping.uppercase(line.unsafe_view(start=from, end=until)),
    )
  }
  (end, style)
}

///|
/// Highlight a fixed-format line. Tabs advance to display tab stops, and
/// spans use offsets into the original UTF-16 text.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @cobol.State::new().tokenize_line("000100* ok")[6].style,
///     Some("comment"),
///   )
/// }
/// ```
pub fn State::tokenize_line(
  self : State,
  line : String,
  tab_size~ : Int32 = 8,
) -> Array[@tokenizer.Span] {
  let tab = if tab_size == 0 { 8L } else { tab_size.to_int64() }
  let mut col = 0L
  @lexer.spans_from_code_units(line, pos => {
    // Only columns 0 through 79 have special meaning. Keep the running
    // column wide so tabs can cross the 32-bit boundary in either direction.
    let (end, style) = self.read_code_unit(line, pos, pos, () => {
      col.clamp(min=-0x8000_0000L, max=80L).to_int()
    })
    for i in pos..<end {
      col += if line[i] == '\t' { tab - col % tab } else { 1L }
    }
    (end, style)
  })
}

///|
/// Return line-relative UTF-16 spans for a complete COBOL source file.
///
/// ```mbt check
/// test {
///   assert_eq(@cobol.tokenize("000100 PROCEDURE DIVISION.\r\n").length(), 2)
/// }
/// ```
pub fn tokenize(
  text : String,
  tab_size~ : Int32 = 8,
) -> Array[Array[@tokenizer.Span]] {
  let s = State::new()
  @tokenizer.lines(text).map(line => s.tokenize_line(line, tab_size~)).collect()
}

///|
/// Copy the lexical state at the current token.
pub fn State::copy(self : State) -> State {
  { ..self, }
}
