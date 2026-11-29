///|
fn delimiter(c : UInt16) -> Bool {
  @tokenizer.is_space(c) ||
  c
  is ('\\'
  | '['
  | ']'
  | '"'
  | '('
  | ')'
  | ','
  | ';'
  | '@'
  | '^'
  | '\u0060'
  | '{'
  | '}'
  | '~')
}

///|
fn digit(c : UInt16) -> Bool {
  c is ('0'..<='9')
}

///|
fn hex(c : UInt16) -> Bool {
  digit(c) || c is ('A'..<='F' | 'a'..<='f')
}

///|
fn number_end(line : String, start : Int32) -> Int32? {
  let first = if line.get(start) is Some('+' | '-') { start + 1 } else { start }
  let digits = @lexer.take_while(line, first, digit)
  guard digits > first else { return None }
  let mut end = digits
  match line.get(digits) {
    Some('x' | 'X' | '/' | 'r' as kind) => {
      let from = digits + 1
      end = match kind {
        '/' => @lexer.take_while(line, from, digit)
        'r' =>
          @lexer.take_while(line, from, c => {
            digit(c) || c is ('A'..<='Z' | 'a'..<='z')
          })
        _ => @lexer.take_while(line, from, hex)
      }
      guard end > from else { return None }
    }
    Some('N') => end += 1
    _ => {
      if line.get(end) == Some('.') {
        end = @lexer.take_while(line, end + 1, digit)
      }
      match line.get(end) {
        Some('M') => end += 1
        Some('e' | 'E') => {
          let from = if line.get(end + 1) is Some('+' | '-') {
            end + 2
          } else {
            end + 1
          }
          end = @lexer.take_while(line, from, digit)
          guard end > from else { return None }
        }
        _ => ()
      }
    }
  }
  match line.get(end) {
    None | Some('#' | '\'') => Some(end)
    Some(c) if delimiter(c) => Some(end)
    _ => None
  }
}

///|
let named_chars : Array[String] = [
  "backspace", "formfeed", "newline", "return", "space", "tab",
]

///|
fn at_delimiter(line : String, pos : Int32) -> Bool {
  !(line.get(pos) is Some(c) && !delimiter(c))
}

///|
fn character_end(line : String, start : Int32) -> Int32? {
  guard line.get(start) == Some('\\') else { return None }
  let from = start + 1
  let mut end = from
  for name in named_chars {
    if line.length() - from >= name.length() &&
      line.unsafe_view(start=from, end=from + name.length()) == name[:] {
      end = from + name.length()
      break
    }
  }
  if end == from && line.get(from) is Some('o' | 'u' | 'x' as prefix) {
    let size = if prefix == 'o' { 3 } else { 4 }
    if line.length() - from > size {
      let mut valid = true
      for i in (from + 1)..<(from + size + 1) {
        let c = line[i]
        if !(if prefix == 'o' { c is ('0'..<='7') } else { hex(c) }) {
          valid = false
          break
        }
      }
      if valid {
        end = from + size + 1
      }
    }
  }
  if end > from && at_delimiter(line, end) {
    return Some(end)
  }
  // The mode's single-character literal consumes one UTF-16 code unit.
  if line.get(from) is Some(c) &&
    !(c is ('\n' | '\r' | '\u2028' | '\u2029')) &&
    at_delimiter(line, from + 1) {
    Some(from + 1)
  } else if at_delimiter(line, from) {
    Some(from)
  } else {
    None
  }
}

///|
fn symbol_end(line : String, start : Int32) -> Int32? {
  // A leading slash is a complete simple symbol and may be repeated.
  // Once a normal symbol begins, all non-delimiters may follow, including
  // namespace separators, dots, digits, hash signs and apostrophes.
  let from = @lexer.take_while(line, start, c => c == '/')
  if line.get(from) is Some(c) && !delimiter(c) {
    if digit(c) || c is ('#' | '\'') {
      return None
    }
    return Some(@lexer.take_while(line, from + 1, c => !delimiter(c)))
  }
  if from > start {
    Some(from)
  } else {
    None
  }
}
